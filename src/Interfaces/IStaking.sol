// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { ISharedErrors } from "./ISharedErrors.sol";
import { Registry } from "../Factory/Registry.sol";

interface IStaking is ISharedErrors {
    /* ---------------------------------- Types --------------------------------- */

    struct Checkpoint {
        uint32 _blockTimestamp;
        uint224 _value;
    }

    struct RedeemRequest {
        Checkpoint[] checkpoints;
        uint256 earliestValidIndex;
        uint256 currentQueuedAmount;
    }

    struct AccountValues {
        uint256 balanceOf;
        uint256 balanceOfToAssets;
        uint256 unqueuedBalanceOf;
        uint256 unqueuedBalanceOfToAssets;
        uint256 queuedBalanceOf;
        uint256 queuedBalanceOfToAssets;
        uint256 claimableRewards;
    }

    struct GlobalValues {
        uint256 totalDeposited;
        uint256 totalSupply;
        uint256 totalAssets;
        uint256 totalClaimedRewards;
        uint256 totalPulledRewards;
        uint256 totalSlashed;
        uint256 totalQueuedShares;
        uint256 totalQueuedSharesToAssets;
        uint256 totalUnquedShares;
        uint256 totalUnquedSharesToAssets;
        uint256 accRewardsPerShare;
    }

    function initialize(
        address tokenToken_,
        address stToken_,
        Registry registry_,
        string memory name_,
        string memory symbol_,
        address treasury_
    )
        external;

    function totalDeposited() external view returns (uint256 assets);

    function totalClaimedRewards() external view returns (uint256 assets);

    function totalPulledRewards() external view returns (uint256 assets);

    function totalSlashed() external view returns (uint256 assets);

    function getRedeemQueueCheckpoints(address owner) external view returns (Checkpoint[] memory);

    function getRedeemQueueCheckpointAt(address owner, uint256 index) external view returns (Checkpoint memory);

    function lockPeriod() external view returns (uint256);

    function totalQueuedShares() external view returns (uint256);

    function checkpointsLength(address owner) external view returns (uint256);

    function earliestValidIndex(address owner) external view returns (uint256);

    function rewardDebt(address owner) external view returns (int256);

    /// @notice Returns the current balance of the owner minus the amount of shares queued for redemption.
    function unqueuedBalanceOf(address owner) external view returns (uint256);

    /// @notice Returns the current queued balance of the owner.
    function queuedBalanceOf(address owner) external view returns (uint256);

    function claimableRewards(address owner) external view returns (uint256 pendingRewards);

    function getAccountValues(address owner) external view returns (AccountValues memory);

    function getGlobalValues() external view returns (GlobalValues memory);

    /// @notice Returns the current bountyManager address.
    function bountyManager() external view returns (address);

    /// @notice Initiate redeem. The 4626 redeem/withdraw cannot be called unless queueWithdraw is first called and the
    /// locking period ends.
    /// @param assets The amount of assets to withdraw.
    /// @param owner The address of the owner of the shares.
    /// @return shares The amount of shares queued for redemption.
    function queueWithdraw(uint256 assets, address owner) external returns (uint256 shares);

    /// @notice Claim all pending rewards for an account. Claiming is for the msg.sender.
    /// @return assets The amount of rewards claimed.
    function claimRewards() external returns (uint256 assets);

    /// @notice Pull rewards into the staking contract from the distributor.
    /// @param rankAmount The cumulative tokenRank rewards earned.
    /// @param stakeAmount The cumulative staking rewards earned.
    /// @param epoch The epoch of the rewards to match root against.
    /// @param proof The merkle proof for the rewards.
    /// @return totalManagedAssets The total amount of assets accounted for by the staking contract.
    function pullRewards(
        uint256 rankAmount,
        uint256 stakeAmount,
        uint256 epoch,
        bytes32[] calldata proof
    )
        external
        returns (uint256 totalManagedAssets);

    /// @notice This function is used to slash from Steeped amount. Only callable by the bounty manager.
    /// @param amount The amount to slash.
    function slash(uint256 amount) external;

    /// @notice Returns the maximum amount of Vault shares that can be redeemed from the owner balance in the Vault,
    /// through a redeem call.
    /// @dev
    /// - NOTE does not conform to ERC4626 as returns current balanceOf. Use checkpoints to determine current avaialbel
    /// to withdraw balances.
    /// - MUST NOT revert.
    function maxRedeem(address owner) external view returns (uint256 maxShares);

    function maxWithdraw(address owner) external view returns (uint256 maxAssets);

    function totalAssets() external view returns (uint256 totalManagedAssets);

    function deposit(uint256 assets, address to) external returns (uint256 shares);

    function convertToAssets(uint256 shares) external view returns (uint256 assets);

    function removeTreasuryFromStaking() external returns (uint256, uint256, uint256);

    function queueTreasury(uint256 assets, uint256 startingIndex) external;
}
