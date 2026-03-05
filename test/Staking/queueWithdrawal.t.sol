// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.20;

import { SharedGivens } from "../SharedGivens.sol";

contract QueueWithdrawal is SharedGivens {
    function test_WhenSenderIsNotTheStaker()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenRewardsHaveBeenPulled
    {
        // It should revert
        vm.expectRevert(NotAuthorized.selector);
        stakingHarness.queueWithdraw(ONE_ETH_WORTH, bob.addr);
    }

    modifier whenSenderIsTheStaker() {
        _;
    }

    function test_WhenUnqueuedBalanceIsLowerThanPreviewWithdraw()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenRewardsHaveBeenPulled
        whenSenderIsTheStaker
    {
        // It should revert
        vm.startPrank(alice.addr);
        vm.expectRevert(InsufficientBalance.selector);
        stakingHarness.queueWithdraw(ONE_ETH_WORTH + 1, alice.addr);
        vm.stopPrank();
    }

    function test_WhenUnqueuedBalanceIsGreaterThanOrEqualToPreviewWithdraw()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenRewardsHaveBeenPulled
        whenSenderIsTheStaker
    {
        uint256 prevAliceStakingBalance = stakingHarness.balanceOf(alice.addr);
        uint256 prevStakingStakedTokenBalance = stakedToken.balanceOf(address(stakingHarness));
        uint256 prevStakedTokenTotalSupply = stakedToken.totalSupply();

        // It should emit LogQueueWithdrawal
        vm.startPrank(alice.addr);
        vm.expectEmit(true, true, true, true);
        emit LogQueueWithdrawal(alice.addr, ONE_ETH_WORTH / 2, ONE_ETH_WORTH / 2);
        stakingHarness.queueWithdraw(ONE_ETH_WORTH / 2, alice.addr);
        vm.stopPrank();

        // It should update rewardDebt
        assertEq(stakingHarness.rewardDebt(alice.addr), -int256(ONE_ETH_WORTH));

        // It should update unqueuedBalanceOf
        assertEq(ONE_ETH_WORTH / 2, stakingHarness.unqueuedBalanceOf(alice.addr));

        // It should update currentQueuedAmount
        assertEq(ONE_ETH_WORTH / 2, stakingHarness.queuedBalanceOf(alice.addr));

        // It should not update shares balanceOf
        assertEq(prevAliceStakingBalance, stakingHarness.balanceOf(alice.addr));

        // It should update checkpoints length
        assertEq(1, stakingHarness.checkpointsLength(alice.addr));

        // It should update _totalQueuedShares
        assertEq(ONE_ETH_WORTH / 2, stakingHarness.totalQueuedShares());

        // It not should burn stToken
        assertEq(prevStakingStakedTokenBalance, stakedToken.balanceOf(address(stakingHarness)));
        assertEq(prevStakedTokenTotalSupply, stakedToken.totalSupply());
    }

    function test_WhenASlashingEventHadOccured()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenRewardsHaveBeenPulled
        whenSenderIsTheStaker
    {
        vm.prank(stakingHarness.bountyManager());
        stakingHarness.slash(ONE_ETH_WORTH / 2);

        // It should burn extra stToken
        vm.prank(alice.addr);
        stakingHarness.queueWithdraw(ONE_ETH_WORTH / 2, alice.addr);

        assertEq(stakedToken.balanceOf(alice.addr), 0);
    }
}
