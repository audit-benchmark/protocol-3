// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { IStaking } from "../Interfaces/IStaking.sol";
import { IBurnable } from "../Interfaces/IBurnable.sol";
import { IMintable } from "../Interfaces/IMintable.sol";
import { IRegistry } from "../Interfaces/IRegistry.sol";
import { ERC4626 } from "@solady/tokens/ERC4626.sol";
import { FixedPointMathLib } from "@solady/utils/FixedPointMathLib.sol";
import { SafeTransferLib } from "@solady/utils/SafeTransferLib.sol";
import { SafeCastLib } from "@solady/utils/SafeCastLib.sol";
import { SafeCast } from "@openzeppelin/utils/math/SafeCast.sol";
import { Initializable } from "@openzeppelin-upgradeable/proxy/utils/Initializable.sol";
import { Registry } from "../Factory/Registry.sol";
import { IDistributor } from "../Interfaces/IDistributor.sol";

interface IVotes {
    function delegate(address delegatee) external;
}

contract Staking is IStaking, ERC4626, Initializable {
    /* -------------------------------- Constants ------------------------------- */

    uint256 private constant ACCUMULATOR_PRECISION = 1e12;

    /* --------------------------------- Globals -------------------------------- */

    // Withdrawal Queue
    uint256 internal _lockPeriod;

    // Token Integrations
    address internal _tokenToken;
    address internal _stToken;

    // Registry
    Registry public registry;

    // ERC20
    string internal _name;
    string internal _symbol;

    // Queuing
    mapping(address owner => RedeemRequest redeemRequest) internal _redeemQueue;

    // Reward accounting
    uint256 internal _totalDeposits;
    uint256 internal _totalRewardsClaimed;
    uint256 internal _totalRewardsPulled;
    uint256 internal _totalSlashed;
    uint256 internal _accRewardsPerShare;
    uint256 internal _totalQueuedShares;

    // Staking accounting
    // MasterChef-like reward debt tracking
    mapping(address staker => int256 rewardDebt) internal _rewardDebt;

    /* --------------------------------- Events --------------------------------- */

    event LogRewardUpdate(uint256 updatedCumulativeRewards, uint256 rewardDelta);
    event LogSlash(uint256 amount);
    event LogClaimRewards(address indexed staker, uint256 assets);
    event LogQueueWithdrawal(address owner, uint256 assets, uint256 shares);
    event LogLockPeriodSet(uint256 duration);

    /* --------------------------------- Errors --------------------------------- */

    error InsufficientQueuedBalance();
    error NoQueuedWithdrawals();
    error ZeroTotalSupply();
    error ZeroDepositError();
    error CheckPointNotYetReached();

    /* ------------------------------- Constructor ------------------------------ */

    constructor() {
        _disableInitializers();
    }

    /// @notice Initialize state variables
    /// @param tokenToken_ The address of the token token
    /// @param stToken_ The address of the stToken token
    /// @param registry_ The address of the registry
    /// @param name_ The name of the Staking token
    /// @param symbol_ The symbol of the Staking token
    /// @param treasury_ The address of the treasury
    function initialize(
        address tokenToken_,
        address stToken_,
        Registry registry_,
        string memory name_,
        string memory symbol_,
        address treasury_
    )
        external
        initializer
    {
        if (tokenToken_ == address(0)) revert ZeroAddress();
        if (stToken_ == address(0)) revert ZeroAddress();
        if (address(registry_) == address(0)) revert ZeroAddress();

        _tokenToken = tokenToken_;
        _stToken = stToken_;
        registry = registry_;
        _name = name_;
        _symbol = symbol_;

        // Set lock period.
        IRegistry.Range memory range = registry.getRange(IRegistry.VariableKey.WITHDRAWAL_DELAY_SECONDS);
        _lockPeriod = range.max;

        // Delegate stToken votes to treasury.
        IVotes(_stToken).delegate(treasury_);
    }

    /* -------------------------- ERC20 Implementations ------------------------- */

    function name() public view override returns (string memory) {
        return _name;
    }

    function symbol() public view override returns (string memory) {
        return _symbol;
    }

    function transfer(address to, uint256 value) public override returns (bool) {
        // Limit transfer to unqueued balance.
        if (value > unqueuedBalanceOf(msg.sender)) revert InsufficientBalance();

        // Update reward accounting.
        _rewardDebt[msg.sender] -= _rewardAmount(unqueuedBalanceOf(msg.sender));

        return super.transfer(to, value);
    }

    function transferFrom(address from, address to, uint256 value) public override returns (bool) {
        // Limit transfer to unqueued balance.
        if (value > unqueuedBalanceOf(from)) revert InsufficientBalance();

        // Update reward accounting.
        _rewardDebt[from] -= _rewardAmount(unqueuedBalanceOf(from));

        return super.transferFrom(from, to, value);
    }

    function mint(uint256, address) public pure override returns (uint256) {
        revert NotImplemented();
    }

    /* ------------------------- ERC4626 Implementations ------------------------ */

    function asset() public view override returns (address) {
        return _tokenToken;
    }

    /* ---------------------------- ERC4626 Overrides --------------------------- */

    function convertToAssets(uint256 shares) public view override(ERC4626, IStaking) returns (uint256 assets) {
        return super.convertToAssets(shares);
    }

    function maxRedeem(address owner) public view override(ERC4626, IStaking) returns (uint256 maxShares) {
        return super.maxRedeem(owner);
    }

    function maxWithdraw(address owner) public view override(ERC4626, IStaking) returns (uint256 maxAssets) {
        return super.maxWithdraw(owner);
    }

    function deposit(uint256 assets, address to) public override(ERC4626, IStaking) returns (uint256 shares) {
        return _depositOverride(msg.sender, assets, to);
    }

    function _withdraw(address by, address to, address owner, uint256 assets, uint256 shares) internal override {
        // Simplifies beforeWithdraw accounting by enforcing msg.sender == owner
        if (msg.sender != owner) revert NotAuthorized();
        // Burn stToken.
        IBurnable(_stToken).burnFrom(address(this), assets);

        // Defer to parent.
        super._withdraw(by, to, owner, assets, shares);
    }

    function _beforeWithdraw(uint256 assets, uint256 shares) internal override {
        // Bounty manager can withdraw without lock.
        if (msg.sender == bountyManager()) {
            // Update deposit accounting.
            _totalDeposits -= assets;
            _totalQueuedShares -= shares;
            return; // early return
        }

        uint224 tally;
        uint256 length = _redeemQueue[msg.sender].checkpoints.length;
        if (length == 0) revert NoQueuedWithdrawals();

        // Traverse through all checkpoints for the staker.
        uint256 i = _redeemQueue[msg.sender].earliestValidIndex;
        for (; i < length;) {
            tally += _redeemQueue[msg.sender].checkpoints[i]._value;

            if (tally >= shares) {
                break;
            }

            unchecked {
                i++;
            }
        }

        // Tally is smaller than assets to be withdrawn.
        if (i == length) revert InsufficientQueuedBalance();

        // Unlock check. Changes to _lockPeriod are retroactive.
        if ((_redeemQueue[msg.sender].checkpoints[i]._blockTimestamp + _lockPeriod) > block.timestamp) {
            revert CheckPointNotYetReached();
        }

        // Update checkpoint accounting.
        _redeemQueue[msg.sender].checkpoints[i]._value = tally - SafeCast.toUint224(shares);
        _redeemQueue[msg.sender].currentQueuedAmount -= shares;
        _redeemQueue[msg.sender].earliestValidIndex = i;

        // Update deposit accounting.
        _totalDeposits -= assets;
        _totalQueuedShares -= shares;
    }

    function totalAssets() public view override(ERC4626, IStaking) returns (uint256 assets) {
        assets = _totalDeposits - _totalSlashed;
    }

    /* ------------------------------ Treasury Only ----------------------------- */

    function setLockPeriod(uint256 duration) public {
        // Check authorization; only treasury can set lock period.
        if (msg.sender != registry.treasuryLookup(address(this))) revert NotAuthorized();

        // Check lock period.
        IRegistry.Range memory range = registry.getRange(IRegistry.VariableKey.WITHDRAWAL_DELAY_SECONDS);
        if (duration < range.min || duration > range.max) revert OutOfBounds();

        // Update lock period.
        _lockPeriod = duration;

        emit LogLockPeriodSet(duration);
    }

    function setDelegate(address delegatee) public {
        // Check authorization; only treasury can set delegate.
        if (msg.sender != registry.treasuryLookup(address(this))) revert NotAuthorized();

        // Set delegate. ERC20Vote emits the event.
        IVotes(_stToken).delegate(delegatee);
    }

    /* ---------------------------- IStaking Getters ---------------------------- */

    function totalDeposited() public view returns (uint256 assets) {
        assets = _totalDeposits;
    }

    function totalClaimedRewards() public view returns (uint256 assets) {
        assets = _totalRewardsClaimed;
    }

    function totalPulledRewards() public view returns (uint256 assets) {
        assets = _totalRewardsPulled;
    }

    function totalSlashed() public view returns (uint256 assets) {
        assets = _totalSlashed;
    }

    function getRedeemQueueCheckpoints(address owner) public view returns (Checkpoint[] memory) {
        return _redeemQueue[owner].checkpoints;
    }

    function getRedeemQueueCheckpointAt(address owner, uint256 index) public view returns (Checkpoint memory) {
        return _redeemQueue[owner].checkpoints[index];
    }

    function lockPeriod() public view returns (uint256) {
        return _lockPeriod;
    }

    function totalQueuedShares() public view returns (uint256) {
        return _totalQueuedShares;
    }

    function checkpointsLength(address owner) public view returns (uint256) {
        return _redeemQueue[owner].checkpoints.length;
    }

    function earliestValidIndex(address owner) public view returns (uint256) {
        return _redeemQueue[owner].earliestValidIndex;
    }

    function rewardDebt(address owner) public view returns (int256) {
        return _rewardDebt[owner];
    }

    function unqueuedBalanceOf(address owner) public view override returns (uint256) {
        return balanceOf(owner) - _redeemQueue[owner].currentQueuedAmount;
    }

    function queuedBalanceOf(address owner) public view override returns (uint256) {
        return _redeemQueue[owner].currentQueuedAmount;
    }

    function claimableRewards(address owner) public view returns (uint256 pendingRewards) {
        int256 rewardAmount = _rewardAmount(unqueuedBalanceOf(owner)) - _rewardDebt[owner];
        return rewardAmount > 0 ? SafeCast.toUint256(rewardAmount) : 0;
    }

    function getAccountValues(address owner) public view returns (AccountValues memory) {
        return AccountValues({
            balanceOf: balanceOf(owner),
            balanceOfToAssets: convertToAssets(balanceOf(owner)),
            unqueuedBalanceOf: unqueuedBalanceOf(owner),
            unqueuedBalanceOfToAssets: convertToAssets(unqueuedBalanceOf(owner)),
            queuedBalanceOf: queuedBalanceOf(owner),
            queuedBalanceOfToAssets: convertToAssets(queuedBalanceOf(owner)),
            claimableRewards: claimableRewards(owner)
        });
    }

    function getGlobalValues() public view returns (GlobalValues memory) {
        return GlobalValues({
            totalDeposited: totalDeposited(),
            totalSupply: totalSupply(),
            totalAssets: totalAssets(),
            totalClaimedRewards: totalClaimedRewards(),
            totalPulledRewards: totalPulledRewards(),
            totalSlashed: totalSlashed(),
            totalQueuedShares: totalQueuedShares(),
            totalQueuedSharesToAssets: convertToAssets(totalQueuedShares()),
            totalUnquedShares: totalSupply() - totalQueuedShares(),
            totalUnquedSharesToAssets: convertToAssets(totalSupply() - totalQueuedShares()),
            accRewardsPerShare: _accRewardsPerShare
        });
    }

    function bountyManager() public view override returns (address) {
        return registry.bountyManager();
    }

    /* ------------------- IStaking State Transition Functions ------------------ */

    /// @notice When a user queues an amount of `assets`, this amount no longer accrues rewards.
    function queueWithdraw(uint256 assets, address owner) public returns (uint256 shares) {
        if (msg.sender != owner) revert NotAuthorized();

        shares = previewWithdraw(assets);

        _queueWithdraw(owner, assets, shares);
    }

    function claimRewards() public returns (uint256 pendingRewards) {
        int256 rewardAmount = _rewardAmount(unqueuedBalanceOf(msg.sender));
        pendingRewards = SafeCast.toUint256(rewardAmount - _rewardDebt[msg.sender]);

        // Update user accounting
        _rewardDebt[msg.sender] = rewardAmount;

        // Interactions
        if (pendingRewards > 0) {
            _totalRewardsClaimed += pendingRewards;
            SafeTransferLib.safeTransfer(_tokenToken, msg.sender, pendingRewards);
        }

        emit LogClaimRewards(msg.sender, pendingRewards);
    }

    function pullRewards(
        uint256 rankAmount,
        uint256 stakeAmount,
        uint256 epoch,
        bytes32[] calldata proof
    )
        public
        returns (uint256 totalManagedAssets)
    {
        if (totalSupply() == 0) revert ZeroTotalSupply();

        uint256 rewardAmount = IDistributor(registry.stakingDistributor()).pullStakingRewards(
            registry.treasuryLookup(address(this)), rankAmount, stakeAmount, epoch, proof
        );

        uint256 totalManagedRewards = _updateRewardAccounting(rewardAmount) - _totalRewardsClaimed;

        return totalManagedRewards + totalAssets();
    }

    /// @notice Slash token from the staking contract.
    /// @dev The burning of stToken ensures that rewards are not slashed, only deposited token is.
    ///      stToken is minted 1:1 on deposit and burned 1:1 on withdrawal and slashing. If insufficient
    ///      deposits (queued for withdrawal or otherwise), the slash will fail.
    function slash(uint256 amount) external {
        // Cache.
        address localBountyManager = bountyManager();

        // Check authorization.
        if (msg.sender != localBountyManager) revert NotAuthorized();

        // Update accouting
        _totalSlashed += amount;

        // Burn stToken.
        IBurnable(_stToken).burnFrom(address(this), amount);

        // Transfer token to bounty manager
        SafeTransferLib.safeTransfer(_tokenToken, localBountyManager, amount);
        emit LogSlash(amount);
    }

    function removeTreasuryFromStaking() external returns (uint256, uint256, uint256) {
        // Cache.
        address localBountyManager = bountyManager();
        address treasury = registry.treasuryLookup(address(this));

        // Check authorization.
        if (msg.sender != localBountyManager) revert NotAuthorized();

        /* ------------------------ Unqueued Balance Handling ----------------------- */
        uint256 shares = unqueuedBalanceOf(treasury);
        uint256 assets;
        if (shares > 0) {
            assets = convertToAssets(shares);
            // Update reward accounting.
            _rewardDebt[treasury] -= _rewardAmount(unqueuedBalanceOf(treasury));

            // Burn stToken.
            IBurnable(_stToken).burnFrom(address(this), assets);

            // Skip queueing.
            _totalQueuedShares += shares;
        }

        /* ------------------------- Queued Balance Handling ------------------------ */

        uint256 queuedShares = _redeemQueue[treasury].currentQueuedAmount;
        uint256 prevEarliestValidIndex = _redeemQueue[treasury].earliestValidIndex;
        uint256 queuedAssets;
        if (queuedShares > 0) {
            queuedAssets = convertToAssets(queuedShares);
            shares += queuedShares;
            assets = convertToAssets(shares);

            // Update checkpoint accounting.

            _redeemQueue[treasury].earliestValidIndex = _redeemQueue[treasury].checkpoints.length;
            _redeemQueue[treasury].currentQueuedAmount = 0;
        }

        // Defer to parent.
        if (assets > 0) super._withdraw(treasury, msg.sender, treasury, assets, shares);

        return (assets, prevEarliestValidIndex, queuedAssets);
    }

    function queueTreasury(uint256 assets, uint256 startingIndex) external {
        // Cache.
        address localBountyManager = bountyManager();
        address treasury = registry.treasuryLookup(address(this));

        // Check authorization.
        if (msg.sender != localBountyManager) revert NotAuthorized();

        // Redeposit.
        uint256 shares = _depositOverride(localBountyManager, assets, treasury);

        // Update checkpoint accounting.
        uint224 tally;
        uint256 length = _redeemQueue[treasury].checkpoints.length;

        // Should never happen.
        if (length == 0) revert NoQueuedWithdrawals();

        // Traverse through all checkpoints for the staker.
        uint256 i = startingIndex;
        for (; i < length;) {
            tally += _redeemQueue[treasury].checkpoints[i]._value;

            if (tally >= shares) {
                break;
            }

            unchecked {
                i++;
            }
        }

        // Branching below checks the need for new checkpoint vs updating existing.
        // castShares > tally mean we need to queue the remainder.
        uint224 castShares = SafeCast.toUint224(shares);
        if (castShares > tally) {
            // Update checkpoint accounting.
            _redeemQueue[treasury].currentQueuedAmount += tally;
            // Share accounting.
            _totalQueuedShares += tally;
            uint256 toQueue = uint256(castShares - tally);
            // If existing queue does not cover the full amount, queue the remainder.
            _queueWithdraw(treasury, convertToAssets(toQueue), toQueue);
        } else {
            // Update checkpoint accounting.
            uint224 difference = tally - castShares;
            uint224 newTally = tally - difference;
            _redeemQueue[treasury].checkpoints[i]._value = newTally;
            _redeemQueue[treasury].currentQueuedAmount += newTally;

            // Share accounting.
            _totalQueuedShares += newTally;

            // Delete consumed checkpoints.
            for (i += 1; i < length; i++) {
                _redeemQueue[treasury].checkpoints.pop();
            }
        }

        _redeemQueue[treasury].earliestValidIndex = startingIndex;
    }

    /* -------------------------------- Internal -------------------------------- */

    function _rewardAmount(uint256 shares) internal view returns (int256 rewardAmount) {
        uint256 supply = totalSupply();

        // @audit can supply later become 0 and cause  a problem
        if (_totalRewardsPulled == 0 || supply == 0) return 0;

        rewardAmount =
            SafeCastLib.toInt256(FixedPointMathLib.fullMulDiv(shares, _accRewardsPerShare, ACCUMULATOR_PRECISION));
    }

    function _updateRewardAccounting(uint256 rewardDelta) internal returns (uint256 updatedCumulativeRewards) {
        uint256 supply = totalSupply() - _totalQueuedShares;

        updatedCumulativeRewards = _totalRewardsPulled + rewardDelta;
        _totalRewardsPulled = updatedCumulativeRewards;

        _accRewardsPerShare += FixedPointMathLib.fullMulDiv(rewardDelta, ACCUMULATOR_PRECISION, supply);

        emit LogRewardUpdate(updatedCumulativeRewards, rewardDelta);
    }

    function _depositOverride(address by, uint256 assets, address to) internal returns (uint256 shares) {
        if (to == address(0)) revert ZeroAddress();

        // Mint stToken
        IMintable(_stToken).mintTo(address(this), assets);

        // Restate solady's but with by set instead of msg.sender/
        if (assets > maxDeposit(to)) revert DepositMoreThanMax();
        shares = previewDeposit(assets);
        _deposit(by, to, assets, shares);

        // Update internal accounting
        _rewardDebt[to] += _rewardAmount(shares);
        _totalDeposits += assets;
    }

    function _queueWithdraw(address owner, uint256 assets, uint256 shares) internal {
        if (shares > unqueuedBalanceOf(owner)) revert InsufficientBalance();

        // Update reward accounting.
        _rewardDebt[owner] -= _rewardAmount(unqueuedBalanceOf(owner));

        // Queue redeem.
        /* solhint-disable-next-line max-line-length */
        _redeemQueue[owner].checkpoints.push(Checkpoint(SafeCast.toUint32(block.timestamp), SafeCast.toUint224(shares)));
        _redeemQueue[owner].currentQueuedAmount += shares;

        // Share accounting.
        _totalQueuedShares += shares;

        emit LogQueueWithdrawal(owner, assets, shares);
    }
}
