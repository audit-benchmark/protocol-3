// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.20;

import { SharedGivens } from "../SharedGivens.sol";

contract PullRewards is SharedGivens {
    modifier givenDistributorHasAssetsToDistribute(uint256 amount) {
        deal(address(token), address(distributor), amount, true);
        _;
    }

    modifier givenAStakerHasDepositedAssets() {
        deal(address(token), alice.addr, ONE_ETH_WORTH, true);
        vm.startPrank(alice.addr);
        token.approve(address(stakingHarness), ONE_ETH_WORTH);
        stakingHarness.deposit(ONE_ETH_WORTH, alice.addr);
        vm.stopPrank();
        _;
    }

    function test_WhenAValidDistributorAddressIsUsedToPullRewards()
        external
        givenSystemIsDeployed
        givenDistributorHasAssetsToDistribute(ONE_ETH_WORTH)
        givenAStakerHasDepositedAssets
    {
        uint256 prevDistributorBalance = token.balanceOf(address(distributor));
        uint256 prevTotalManagedAssets =
            stakingHarness.totalAssets() + stakingHarness.totalPulledRewards() - stakingHarness.totalClaimedRewards();
        uint256 prevTotalPulledRewards = stakingHarness.totalPulledRewards();
        uint256 prevAliceClaimableRewards = stakingHarness.claimableRewards(alice.addr);
        uint256 prevAccRewardsPerShare = stakingHarness.exposed_accRewardsPerShare();

        // It emits a `LogRewardUpdate` event with the distributor the amount and the proof
        bytes32[] memory proof = new bytes32[](1);
        vm.expectEmit(true, true, true, true);
        emit LogRewardUpdate(ONE_ETH_WORTH, ONE_ETH_WORTH);
        uint256 res = stakingHarness.pullRewards(0, ONE_ETH_WORTH, 0, proof);

        // It reduces the distributor's token balance by the `amount`
        assertEq(prevDistributorBalance - ONE_ETH_WORTH, token.balanceOf(address(distributor)));

        // It increases `_totalPulledRewards` by the `amount`
        assertEq(prevTotalPulledRewards + ONE_ETH_WORTH, stakingHarness.totalPulledRewards());

        // It returns the `totalManagedAssets`
        assertEq(
            prevTotalManagedAssets + ONE_ETH_WORTH,
            stakingHarness.totalAssets() + stakingHarness.totalPulledRewards() - stakingHarness.totalClaimedRewards()
        );

        assertEq(
            res,
            stakingHarness.totalAssets() + stakingHarness.totalPulledRewards() - stakingHarness.totalClaimedRewards()
        );

        // It increases _accRewardsPerShare
        // 1e12 is ONE_ETH_WORTH * ACCUMULATOR_PRECISION / supply ... i.e (1 eth * 1e12 / 1 eth)
        assertEq(prevAccRewardsPerShare + 1e12, stakingHarness.exposed_accRewardsPerShare());

        // It Increases Staker's claimable rewards
        assertEq(prevAliceClaimableRewards + ONE_ETH_WORTH, stakingHarness.claimableRewards(alice.addr));
    }

    function test_WhenHalfTheAssetsHaveBeenSlashed()
        external
        givenSystemIsDeployed
        givenDistributorHasAssetsToDistribute(ONE_ETH_WORTH)
        givenAStakerHasDepositedAssets
    {
        uint256 prevTotalManagedAssets =
            stakingHarness.totalAssets() + stakingHarness.totalPulledRewards() - stakingHarness.totalClaimedRewards();
        uint256 prevAliceClaimableRewards = stakingHarness.claimableRewards(alice.addr);

        vm.prank(stakingHarness.bountyManager());
        stakingHarness.slash(ONE_ETH_WORTH / 2);

        bytes32[] memory proof = new bytes32[](1);
        uint256 res = stakingHarness.pullRewards(0, ONE_ETH_WORTH, 0, proof);

        // It returns the `totalManagedAssets`
        assertEq(
            prevTotalManagedAssets + (ONE_ETH_WORTH / 2),
            stakingHarness.totalAssets() + stakingHarness.totalPulledRewards() - stakingHarness.totalClaimedRewards()
        );

        assertEq(
            res,
            stakingHarness.totalAssets() + stakingHarness.totalPulledRewards() - stakingHarness.totalClaimedRewards()
        );

        // It Increases Staker's claimable rewards
        assertEq(prevAliceClaimableRewards + ONE_ETH_WORTH, stakingHarness.claimableRewards(alice.addr));
    }

    function test_WhenADistributorPullsRewardsMultipleTimes()
        external
        givenSystemIsDeployed
        givenDistributorHasAssetsToDistribute(ONE_ETH_WORTH * 2)
        givenAStakerHasDepositedAssets
    {
        uint256 prevTotalPulledRewards = stakingHarness.totalPulledRewards();

        // It emits a `LogRewardUpdate` event with the distributor the amount and the proof
        bytes32[] memory proof = new bytes32[](1);
        stakingHarness.pullRewards(0, ONE_ETH_WORTH, 0, proof);
        //  ONE_ETH_WORTH * 2 as it's a cumulative number. This second call pulls ONE_ETH_WORTH.
        stakingHarness.pullRewards(0, ONE_ETH_WORTH * 2, 0, proof);

        // It should increase the `_totalPulledRewards`
        assertEq(prevTotalPulledRewards + ONE_ETH_WORTH * 2, stakingHarness.totalPulledRewards());
    }

    function test_GivenNoStakerHasDepositedAssets()
        external
        givenSystemIsDeployed
        givenDistributorHasAssetsToDistribute(ONE_ETH_WORTH)
    {
        // It should revert with `ZeroTotalSupply` error
        bytes32[] memory proof = new bytes32[](1);
        vm.expectRevert(ZeroTotalSupply.selector);
        stakingHarness.pullRewards(0, ONE_ETH_WORTH, 0, proof);
    }

    function test_GivenTheDistributorHasNoAssetsToDistribute()
        external
        givenSystemIsDeployed
        givenAStakerHasDepositedAssets
    {
        // It should revert with `TransferFailed` error
        bytes32[] memory proof = new bytes32[](1);
        vm.expectRevert(TransferFailed.selector);
        stakingHarness.pullRewards(0, ONE_ETH_WORTH, 0, proof);
    }
}
