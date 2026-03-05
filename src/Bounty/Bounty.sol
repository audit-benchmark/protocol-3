// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { Ownable2StepUpgradeable } from "@openzeppelin-upgradeable/access/Ownable2StepUpgradeable.sol";
import { SafeTransferLib } from "@solady/utils/SafeTransferLib.sol";
import { FixedPointMathLib } from "@solady/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "@solady/utils/SafeCastLib.sol";
import { IStaking } from "../Interfaces/IStaking.sol";
import { ISharedErrors } from "../Interfaces/ISharedErrors.sol";
import { IRegistry } from "../Interfaces/IRegistry.sol";
import { Registry } from "../Factory/Registry.sol";
import { Reporter } from "../Bounty/Reporter.sol";
import { Distributor } from "../Distributions/Distributor.sol";

contract Bounty is Ownable2StepUpgradeable {
    using SafeCastLib for uint256;
    /* --------------------------------- Errors --------------------------------- */

    error InvalidStateTransition();
    error InvalidReportId();
    error InvalidAmount();
    error NotAutorized();
    error MaxAppealsReached();
    error NotExpired();
    error AlreadyExpired();
    error MaxExtensionsReached();
    error InvalidSetting();

    /* ---------------------------------- Types --------------------------------- */

    enum States {
        CREATED,
        ACCEPTED,
        REJECTED,
        DISPUTED,
        MISSED,
        EXTENSION_REQUESTED,
        CLOSED,
        WITHDRAWN,
        DAO_REVIEW,
        SLASHED_MISSED,
        SLASHED_REJECTED,
        SLASHED_ACCEPTED
    }

    struct ReportInfo {
        States state;
        uint8 triageExtensions;
        uint8 appealLevel;
        address reporter;
        uint256 staked;
        uint128 expiresAt;
        uint128 disputeWindowExpires;
        bytes32 reportHash;
        uint256 tokenId;
    }

    struct Shortfall {
        uint256 treasuryOnlyToBurn;
        uint256 treasuryOnlyReporter;
        uint256 poolExclTreasuryToBurn;
        uint256 poolExclTreasuryReporter;
    }

    /* --------------------------------- Events --------------------------------- */

    event LogReportCreated(uint256 indexed id, address indexed reporter);
    event LogStateTransition(uint256 indexed id, States oldState, States newState);

    /* -------------------------------- Constants ------------------------------- */

    uint256 public constant TWENTY = 20_000;
    uint256 public constant EIGHTY = 80_000;
    uint256 public constant ONE_HUNDRED = 100_000;

    /* --------------------------------- Storage -------------------------------- */

    // Cached system contracts.
    address public tokenToken;
    IStaking public staking;
    Registry public registry;

    // Timeouts and limits.
    uint256 public triageTimeout;
    uint256 public appealTimeout;
    uint256 public maxExtensions;

    // Main report state tracking.
    mapping(uint256 id => ReportInfo bounty) public reports;
    // If cannot slash immediately, shortfall is queued.
    mapping(address reporter => Shortfall slashableAmount) public slashingQueue;
    // Bond amount must fall within this range.
    IRegistry.Range public bondRange;
    // Report id counter.
    uint256 public counter;
    // Cache amount to burn if BurnEscrow is not deployed.
    uint256 public sendToBurnEscrow;

    /* ------------------------------- Constructor ------------------------------ */

    constructor() {
        _disableInitializers();
    }

    function initialize(
        address _tokenToken,
        address _treasury,
        IStaking _staking,
        Registry _registry
    )
        external
        initializer
    {
        // From args.
        tokenToken = _tokenToken;
        staking = _staking;
        registry = _registry;
        __Ownable_init_unchained(_treasury);

        // From registry.
        triageTimeout = _registry.getRange(IRegistry.VariableKey.FIX_TIMEOUT_SECONDS).max;
        appealTimeout = _registry.getRange(IRegistry.VariableKey.APPEAL_TIMEOUT_SECONDS).max;
        bondRange = _registry.getRange(IRegistry.VariableKey.BOND_AMOUNT);
        maxExtensions = _registry.getRange(IRegistry.VariableKey.EXTENSION_COUNT).max;
    }

    /* ----------------------------- Owner Functions ---------------------------- */

    function setTriageTimeout(uint256 timeout) external onlyOwner {
        // Validate against global range.
        IRegistry.Range memory registryRange = registry.getRange(IRegistry.VariableKey.FIX_TIMEOUT_SECONDS);
        if (timeout < registryRange.min || timeout > registryRange.max) revert InvalidSetting();

        // Update.
        triageTimeout = timeout;
    }

    function setAppealTimeout(uint256 timeout) external onlyOwner {
        // Validate against global range.
        IRegistry.Range memory registryRange = registry.getRange(IRegistry.VariableKey.APPEAL_TIMEOUT_SECONDS);
        if (timeout < registryRange.min || timeout > registryRange.max) revert InvalidSetting();

        // Update.
        appealTimeout = timeout;
    }

    function setBondRange(IRegistry.Range memory range) external onlyOwner {
        // Validate against global range.
        IRegistry.Range memory registryRange = registry.getRange(IRegistry.VariableKey.BOND_AMOUNT);
        if (range.min > range.max) revert InvalidSetting();
        if (range.min < registryRange.min || range.max > registryRange.max) revert InvalidSetting();

        // Update.
        bondRange = range;
    }

    function setMaxExtensions(uint256 max) external onlyOwner {
        // Validate against global range.
        IRegistry.Range memory registryRange = registry.getRange(IRegistry.VariableKey.EXTENSION_COUNT);
        if (max < registryRange.min || max > registryRange.max) revert InvalidSetting();

        // Update.
        maxExtensions = max;
    }

    /* ----------------------- State Transition Functions ----------------------- */

    function createReport(uint256 bondAmount, bytes32 reportHash) external returns (uint256 id) {
        // Validate within range.
        IRegistry.Range memory range = bondRange;
        if (bondAmount < range.min || bondAmount > range.max) revert InvalidAmount();

        // Create report.
        id = counter;
        counter++;
        reports[id].state = States.CREATED;
        reports[id].reporter = msg.sender;
        reports[id].staked = bondAmount;
        reports[id].expiresAt = (block.timestamp + triageTimeout).toUint128();
        reports[id].reportHash = reportHash;

        // Transfer bond.
        SafeTransferLib.safeTransferFrom(tokenToken, msg.sender, address(this), bondAmount);

        emit LogReportCreated(id, msg.sender);
        return id;
    }

    function appealDecision(uint256 id, uint256 bondAmount, bytes32 reportHash) external {
        // Check sender.
        onlyReporter(reports[id].reporter);

        // Check state transition.
        States oldState = reports[id].state;
        if (!_validToDisputed(oldState)) revert InvalidStateTransition();

        // Check max appeals.
        if (reports[id].appealLevel > 2) revert MaxAppealsReached();

        // Check expiry not passed.
        if (block.timestamp > reports[id].disputeWindowExpires) revert AlreadyExpired();

        // Check bond amount.
        uint256 prevBondAmount = reports[id].staked;
        if (bondAmount < prevBondAmount) revert InvalidAmount();

        // Update state. // 0 is first time, 1 is second time, 2 is final time and defers to DAO.
        if (reports[id].appealLevel < 2) {
            reports[id].state = States.DISPUTED;
            reports[id].expiresAt = (block.timestamp + triageTimeout).toUint128();

            // Emit event.
            emit LogStateTransition(id, oldState, States.DISPUTED);
        } else {
            // Superfluous check (appealLevel == 1) but needed in future revision.
            reports[id].state = States.DAO_REVIEW;

            // Emit event. Log both for indexer.
            emit LogStateTransition(id, oldState, States.DISPUTED);
            emit LogStateTransition(id, States.DISPUTED, States.DAO_REVIEW);
        }

        reports[id].reportHash = reportHash;
        reports[id].staked = bondAmount + prevBondAmount;
        reports[id].appealLevel++;
        // Reset to permit another extension.
        reports[id].triageExtensions = 0;

        // Transfer increased bond.
        SafeTransferLib.safeTransferFrom(tokenToken, msg.sender, address(this), bondAmount);
    }

    function pullBountyPayment() external {
        // Check sender.
        Shortfall memory shortfall = slashingQueue[msg.sender];

        _slashFunds(msg.sender, shortfall, 0);
    }

    function pullTreasuryPaymentDistributor(
        uint256 _rankAmount,
        uint256 _stakeAmount,
        uint256 _slashAmount,
        uint256 _epoch,
        bytes32[] calldata _merkleProof
    )
        external
    {
        // Check valid amount.
        Shortfall memory shortfall = slashingQueue[msg.sender];
        uint256 totalAmount = shortfall.treasuryOnlyToBurn + shortfall.treasuryOnlyReporter;
        if (_slashAmount > totalAmount) revert InvalidAmount();

        (uint256 revToSlashTreasuryToBurn, uint256 revToSlashTreasuryReporter) = _slashOrCacheAmount(
            msg.sender, _slashAmount, shortfall.treasuryOnlyToBurn, shortfall.treasuryOnlyReporter, true
        );

        // Confirm distributor exists.
        address distributor = registry.tokenRankDistributor();
        if (distributor == address(0)) revert ISharedErrors.MissingDeployment();

        // Slash. Reverts on failure.
        Distributor(distributor).slashUnclaimedRewards(
            address(this), _rankAmount, _stakeAmount, _slashAmount, _epoch, _merkleProof
        );

        // Transfer.
        if (revToSlashTreasuryToBurn > 0) _toBurnEscrow(revToSlashTreasuryToBurn);
        SafeTransferLib.safeTransfer(tokenToken, msg.sender, revToSlashTreasuryReporter);
    }

    function withdrawReport(uint256 id) external {
        // Check sender.
        onlyReporter(reports[id].reporter);

        // Check state transition.
        States oldState = reports[id].state;
        if (!_validToWithdrawn(oldState)) revert InvalidStateTransition();

        // Update state.
        reports[id].state = States.WITHDRAWN;
        reports[id].disputeWindowExpires = 0;

        // Emit event.
        emit LogStateTransition(id, oldState, States.WITHDRAWN);

        // Slash self.
        slashReporter(id);
    }

    /* ------------------------- Owner State Transitions ------------------------ */

    function requestExtension(uint256 id) external onlyOwner {
        // Check state transition.
        States oldState = reports[id].state;
        if (!_validToExtensionRequested(oldState)) revert InvalidStateTransition();

        // Check expiry passed.
        if (block.timestamp > reports[id].expiresAt) revert AlreadyExpired();

        // Check max extensions.
        if (reports[id].triageExtensions >= maxExtensions) revert MaxExtensionsReached();

        // Update state. v1 does not permit more than 1 extension.
        if (reports[id].triageExtensions != 0) revert MaxExtensionsReached();

        reports[id].expiresAt = (reports[id].expiresAt + triageTimeout).toUint128();
        reports[id].triageExtensions++;

        // Emit both for indexer.
        emit LogStateTransition(id, oldState, States.EXTENSION_REQUESTED);
        emit LogStateTransition(id, States.EXTENSION_REQUESTED, oldState);
    }

    function acceptReport(uint256 id) external onlyOwner {
        // Check state transition.
        States oldState = reports[id].state;
        if (!_validToAccepted(oldState)) revert InvalidStateTransition();

        _acceptReport(id, oldState);
    }

    function rejectReport(uint256 id) external onlyOwner {
        // Check state transition.
        States oldState = reports[id].state;
        if (!_validToRejected(oldState)) revert InvalidStateTransition();

        // Update state.
        reports[id].state = States.REJECTED;
        reports[id].disputeWindowExpires = (block.timestamp + appealTimeout).toUint128();

        // Emit event.
        emit LogStateTransition(id, oldState, States.REJECTED);
    }

    /* -------------------------- DAO State Transitions ------------------------- */

    function daoDecision(uint256 id, bool accept) external {
        // Validate sender is registry owner.
        if (registry.hasAllRoles(msg.sender, registry.DAO_REPORT_RESOLUTION_ROLE())) {
            revert ISharedErrors.NotAuthorized();
        }

        // Check state transition.
        States oldState = reports[id].state;
        if (oldState != States.DAO_REVIEW) revert InvalidStateTransition();

        // Update state.
        if (accept) {
            _acceptReport(id, oldState);
        } else {
            reports[id].state = States.REJECTED;
            // No appeal window.
            reports[id].disputeWindowExpires = block.timestamp.toUint128();
            emit LogStateTransition(id, oldState, States.REJECTED);
            // Slash reporter.
            slashReporter(id);
        }
    }

    /* --------------------------------- Public --------------------------------- */

    function tryBurn() external {
        if (sendToBurnEscrow > 0 && registry.burnEscrow() != address(0)) {
            SafeTransferLib.safeTransfer(tokenToken, registry.burnEscrow(), sendToBurnEscrow);
            sendToBurnEscrow = 0;
        }
    }

    function missed(uint256 id) external {
        // Check state transition.
        States oldState = reports[id].state;
        if (!_validToMissed(oldState)) revert InvalidStateTransition();
        if (block.timestamp < reports[id].expiresAt) revert NotExpired();

        // Update state.
        reports[id].state = States.CLOSED;

        // Process slashing.
        _slash(id, States.SLASHED_MISSED);

        // Emit event. Log all for indexer.
        emit LogStateTransition(id, oldState, States.MISSED);
        emit LogStateTransition(id, States.MISSED, States.SLASHED_MISSED);
        emit LogStateTransition(id, States.SLASHED_MISSED, States.SLASHED_MISSED);
    }

    function slashReporter(uint256 id) public {
        // Check state transition.
        States oldState = reports[id].state;
        if (!_validToSlashedRejected(oldState)) revert InvalidStateTransition();

        // Check appeal window passed.
        if (block.timestamp < reports[id].disputeWindowExpires) revert NotExpired();

        // Update state.
        reports[id].state = States.CLOSED;

        // Burn 20% of the staked amount.
        uint256 toBurn = twentyPercent(reports[id].staked);
        _toBurnEscrow(toBurn);

        // Send remainder to treasury.
        SafeTransferLib.safeTransfer(tokenToken, owner(), reports[id].staked);

        // Emit event. Log both for indexer.
        emit LogStateTransition(id, oldState, States.SLASHED_REJECTED);
        emit LogStateTransition(id, States.SLASHED_REJECTED, States.CLOSED);
    }

    /* ------------------------- State Transition Checks ------------------------ */

    function _validToAccepted(States oldState) internal pure returns (bool) {
        return (oldState == States.CREATED || oldState == States.DISPUTED);
    }

    function _validToExtensionRequested(States oldState) internal pure returns (bool) {
        return (oldState == States.CREATED || oldState == States.DISPUTED);
    }

    function _validToRejected(States oldState) internal pure returns (bool) {
        return (oldState == States.CREATED || oldState == States.DISPUTED);
    }

    function _validToDisputed(States oldState) internal pure returns (bool) {
        return (oldState == States.REJECTED);
    }

    function _validToMissed(States oldState) internal pure returns (bool) {
        return (oldState == States.CREATED || oldState == States.DISPUTED);
    }

    function _validToSlashedRejected(States oldState) internal pure returns (bool) {
        return (oldState == States.REJECTED || oldState == States.WITHDRAWN);
    }

    function _validToWithdrawn(States oldState) internal pure returns (bool) {
        return (oldState == States.CREATED || oldState == States.DISPUTED || oldState == States.DAO_REVIEW);
    }

    /* --------------------------------- Helpers -------------------------------- */

    function onlyReporter(address reporter) internal view {
        if (msg.sender != reporter) revert NotAutorized();
    }

    function twentyPercent(uint256 amount) internal pure returns (uint256) {
        return FixedPointMathLib.fullMulDiv(amount, TWENTY, ONE_HUNDRED);
    }

    function _toBurnEscrow(uint256 amount) internal {
        // Blind transfer, if does not exist, store balance for later.
        if (registry.burnEscrow() == address(0)) {
            sendToBurnEscrow += amount;
        } else {
            SafeTransferLib.safeTransfer(tokenToken, registry.burnEscrow(), sendToBurnEscrow + amount);
            sendToBurnEscrow = 0;
        }
    }

    function _slashOrCacheAmount(
        address reporter,
        uint256 totalAvaialble,
        uint256 amountBurn,
        uint256 amountReporter,
        bool isTreasuryPool
    )
        internal
        returns (uint256, uint256)
    {
        uint256 shortfallReporter;
        uint256 shortfallBurn;
        uint256 totalAmount = amountReporter + amountBurn;
        uint256 availableBurn = amountBurn;
        uint256 availableReporter = amountReporter;

        // If there no shortfall proceed.
        if (totalAvaialble >= totalAmount) return (availableBurn, availableReporter);

        // Otherwise queue for later.
        availableReporter =
            totalAvaialble > 0 ? FixedPointMathLib.fullMulDiv(amountReporter, totalAvaialble, totalAmount) : 0;
        availableBurn = totalAvaialble - availableReporter;

        unchecked {
            // Already checked above. @audit confirm.
            shortfallReporter = amountReporter - availableReporter;
            shortfallBurn = amountBurn - availableBurn;
        }

        if (isTreasuryPool) {
            slashingQueue[reporter].treasuryOnlyReporter += shortfallReporter;
            slashingQueue[reporter].treasuryOnlyToBurn += shortfallBurn;
        } else {
            slashingQueue[reporter].poolExclTreasuryReporter += shortfallReporter;
            slashingQueue[reporter].poolExclTreasuryToBurn += shortfallBurn;
        }

        return (availableBurn, availableReporter);
    }

    function _splitByBurnPct(
        uint256 amount,
        uint256 burnPct
    )
        internal
        pure
        returns (uint256 toBurn, uint256 toReporter)
    {
        if (burnPct == TWENTY) {
            toBurn = twentyPercent(amount);
            return (toBurn, amount - toBurn);
        } else if (burnPct == ONE_HUNDRED) {
            return (amount, 0);
        } else {
            revert InvalidAmount();
        }
    }

    // @audit can this be done algebraically rather than transferring funds around.
    function _slash(uint256 id, States reason) internal {
        uint256 totalToSlashPool;
        uint256 totalToSlashTreasury;
        uint256 totalStaked = reports[id].staked;
        address reporter = reports[id].reporter;
        uint256 pctToBurn;

        // Depending on the reason, the amount to slash is different.
        if (reason == States.SLASHED_MISSED) {
            totalToSlashPool = totalStaked * 2;
            totalToSlashTreasury = totalStaked * 10;
            pctToBurn = ONE_HUNDRED;
        } else if (reason == States.SLASHED_ACCEPTED) {
            totalToSlashPool = totalStaked * 5;
            totalToSlashTreasury = totalStaked * 10;
            pctToBurn = TWENTY;
        } else {
            revert InvalidStateTransition();
        }

        (uint256 treasuryToBurn, uint256 treasuryToReporter) = _splitByBurnPct(totalToSlashTreasury, pctToBurn);
        (uint256 poolToBurn, uint256 poolToReporter) = _splitByBurnPct(totalToSlashPool, pctToBurn);

        _slashFunds(
            reporter,
            Shortfall({
                treasuryOnlyToBurn: treasuryToBurn,
                treasuryOnlyReporter: treasuryToReporter,
                poolExclTreasuryToBurn: poolToBurn,
                poolExclTreasuryReporter: poolToReporter
            }),
            totalStaked
        );
    }

    function _slashFunds(address reporter, Shortfall memory shortfall, uint256 totalStaked) internal {
        // We remove the treasury's staked amount to exclude from pool slashing.
        // The funds are now in this contract.
        (uint256 totalAvailableForTreasury, uint256 earliestValidIndex, uint256 queuedAmount) =
            staking.removeTreasuryFromStaking();
        // @audit would save gas on calls by adding getters on staking.
        uint256 totalAvaialbleForPool = staking.totalAssets() - staking.convertToAssets(staking.totalQueuedShares());

        // Determine how much can be slashed now, queue the remainder for later.
        // For each of the treasury's share of the pool and the remaining staking pool share.
        (uint256 revToSlashTreasuryToBurn, uint256 revToSlashTreasuryReporter) = _slashOrCacheAmount(
            reporter, totalAvailableForTreasury, shortfall.treasuryOnlyToBurn, shortfall.treasuryOnlyReporter, true
        );
        (uint256 revToSlashPoolToBurn, uint256 revToSlashPoolReporter) = _slashOrCacheAmount(
            reporter, totalAvaialbleForPool, shortfall.poolExclTreasuryToBurn, shortfall.poolExclTreasuryReporter, false
        );

        // Pulls staking pool funds into this contract.
        uint256 revToSlashPool = revToSlashPoolToBurn + revToSlashPoolReporter;
        if (revToSlashPool > 0) staking.slash(revToSlashPool);

        // Conduct burn.
        uint256 totalBurn = revToSlashPoolToBurn + revToSlashTreasuryToBurn;
        if (totalBurn > 0) _toBurnEscrow(totalBurn);

        // Return reporter's staked amount plus any additional earned from report.
        SafeTransferLib.safeTransfer(
            tokenToken, reporter, revToSlashTreasuryReporter + revToSlashPoolReporter + totalStaked
        );

        // Early if no need to return treasury's staked amount to staking.
        uint256 revToSlashTreasury = revToSlashTreasuryToBurn + revToSlashTreasuryReporter;
        if (totalAvailableForTreasury <= revToSlashTreasury) return;
        uint256 treasuryToReturn;
        unchecked {
            // Checked above.
            treasuryToReturn = totalAvailableForTreasury - revToSlashTreasury;
        }

        if (queuedAmount > 0 && treasuryToReturn > queuedAmount) {
            // Requeue and deposit.
            SafeTransferLib.safeApprove(tokenToken, address(staking), treasuryToReturn);
            treasuryToReturn -= queuedAmount;
            staking.deposit(treasuryToReturn, registry.treasuryLookup(address(this)));
            staking.queueTreasury(queuedAmount, earliestValidIndex);
        } else if (queuedAmount > 0 && treasuryToReturn < queuedAmount) {
            // Requeue only.
            SafeTransferLib.safeApprove(tokenToken, address(staking), treasuryToReturn);
            staking.queueTreasury(treasuryToReturn, earliestValidIndex);
        } else {
            // Deposit only.
            SafeTransferLib.safeApprove(tokenToken, address(staking), treasuryToReturn);
            staking.deposit(treasuryToReturn, registry.treasuryLookup(address(this)));
        }
    }

    function _acceptReport(uint256 id, States oldState) internal {
        // Update state.
        reports[id].state = States.CLOSED;

        // Mint reporter NFT.
        reports[id].tokenId = Reporter(registry.reporter()).mint(reports[id].reporter);

        // Process slashing.
        _slash(id, States.SLASHED_ACCEPTED);

        // Emit event.
        emit LogStateTransition(id, oldState, States.ACCEPTED);
        emit LogStateTransition(id, States.ACCEPTED, States.SLASHED_ACCEPTED);
        emit LogStateTransition(id, States.SLASHED_ACCEPTED, States.CLOSED);
    }
}
