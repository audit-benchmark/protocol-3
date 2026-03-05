// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

interface IDistributor {
    function publishMerkleRoot(bytes32 _root, uint256 _epoch, uint256 _toBurn) external;

    function pullRankRewards(
        address pool,
        uint256 cumulativeRankAmount,
        uint256 cumulativeStakeAmount,
        uint256 epoch,
        bytes32[] calldata proof
    )
        external
        returns (uint256 rewardAmount);

    function pullStakingRewards(
        address pool,
        uint256 cumulativeRankAmount,
        uint256 cumulativeStakeAmount,
        uint256 epoch,
        bytes32[] calldata proof
    )
        external
        returns (uint256 rewardAmount);

    function slashUnclaimedRewards(
        address pool,
        uint256 cumulativeRankAmount,
        uint256 cumulativeStakeAmount,
        uint256 slashAmount,
        uint256 epoch,
        bytes32[] calldata proof
    )
        external;
}
