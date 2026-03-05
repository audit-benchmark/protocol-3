// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.20;

import { SharedGivens } from "../SharedGivens.sol";

contract Withdraw is SharedGivens {
    modifier givenAStakerHasQueuedAWithdrawal(uint256 amount) {
        vm.startPrank(alice.addr);
        stakedToken.approve(address(stakingHarness), amount);
        stakingHarness.queueWithdraw(amount, alice.addr);
        vm.stopPrank();
        _;
    }

    modifier whenTheyWaitForTheWithdrawalPeriodToPass() {
        vm.warp(block.timestamp + stakingHarness.lockPeriod());
        _;
    }

    function test_WhenTheyWithdrawAPartialAmount()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenAStakerHasQueuedAWithdrawal(ONE_ETH_WORTH / 4)
        givenAStakerHasQueuedAWithdrawal(ONE_ETH_WORTH / 4)
        whenTheyWaitForTheWithdrawalPeriodToPass
    {
        uint256 stakerTokenBalanceBefore = token.balanceOf(alice.addr);
        uint256 stakerStakedBalanceBefore = stakingHarness.balanceOf(alice.addr);
        uint256 stakerQueuedBalanceBefore = stakingHarness.queuedBalanceOf(alice.addr);
        uint256 stakingTotalSupplyBefore = stakingHarness.totalSupply();
        uint256 stakingTotalDepositsBefore = stakingHarness.totalDeposited();
        uint256 stakingTotalQueuedSharesBefore = stakingHarness.totalQueuedShares();
        uint256 stakingEarliestValidIndexBefore = stakingHarness.earliestValidIndex(alice.addr);
        uint256 stakingCheckpointLengthBefore = stakingHarness.checkpointsLength(alice.addr);

        // It logs a Withdraw event
        vm.startPrank(alice.addr);
        vm.expectEmit(true, true, true, true);
        emit Withdraw(alice.addr, alice.addr, alice.addr, ONE_ETH_WORTH / 2, ONE_ETH_WORTH / 2);
        stakingHarness.withdraw(ONE_ETH_WORTH / 2, alice.addr, alice.addr);
        vm.stopPrank();

        // It increases the staker's token balance
        assertEq(token.balanceOf(alice.addr), stakerTokenBalanceBefore + ONE_ETH_WORTH / 2);

        // It decreases the staker's staked balance
        assertEq(stakingHarness.balanceOf(alice.addr), stakerStakedBalanceBefore - ONE_ETH_WORTH / 2);

        // It decreases the staker's queued balance
        assertEq(stakingHarness.queuedBalanceOf(alice.addr), stakerQueuedBalanceBefore - ONE_ETH_WORTH / 2);

        // It decreases the staking total supply
        assertEq(stakingHarness.totalSupply(), stakingTotalSupplyBefore - ONE_ETH_WORTH / 2);

        // It does not update the checkpoint length
        assertEq(stakingHarness.checkpointsLength(alice.addr), stakingCheckpointLengthBefore);

        // It decreases the totalDeposits
        assertEq(stakingHarness.totalDeposited(), stakingTotalDepositsBefore - ONE_ETH_WORTH / 2);

        // It decreases the totalQueuedShares
        assertEq(stakingHarness.totalQueuedShares(), stakingTotalQueuedSharesBefore - ONE_ETH_WORTH / 2);

        // It updates the earliestValidIndex
        assertEq(stakingHarness.earliestValidIndex(alice.addr), stakingEarliestValidIndexBefore + 1);
    }

    function test_WhenTheyWithdrawTheFullAmount()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenAStakerHasQueuedAWithdrawal(ONE_ETH_WORTH / 4)
        givenAStakerHasQueuedAWithdrawal(ONE_ETH_WORTH / 4)
        givenAStakerHasQueuedAWithdrawal(ONE_ETH_WORTH / 4)
        givenAStakerHasQueuedAWithdrawal(ONE_ETH_WORTH / 4)
        whenTheyWaitForTheWithdrawalPeriodToPass
    {
        uint256 stakerTokenBalanceBefore = token.balanceOf(alice.addr);
        uint256 stakerStakedBalanceBefore = stakingHarness.balanceOf(alice.addr);
        uint256 stakerQueuedBalanceBefore = stakingHarness.queuedBalanceOf(alice.addr);
        uint256 stakingTotalSupplyBefore = stakingHarness.totalSupply();
        uint256 stakingTotalDepositsBefore = stakingHarness.totalDeposited();
        uint256 stakingTotalQueuedSharesBefore = stakingHarness.totalQueuedShares();
        uint256 stakingCheckpointLengthBefore = stakingHarness.checkpointsLength(alice.addr);

        // It logs a Withdraw event
        vm.startPrank(alice.addr);
        vm.expectEmit(true, true, true, true);
        emit Withdraw(alice.addr, alice.addr, alice.addr, ONE_ETH_WORTH, ONE_ETH_WORTH);
        stakingHarness.withdraw(ONE_ETH_WORTH, alice.addr, alice.addr);
        vm.stopPrank();

        // It increases the staker's token balance
        assertEq(token.balanceOf(alice.addr), stakerTokenBalanceBefore + ONE_ETH_WORTH);

        // It decreases the staker's staked balance
        assertEq(stakingHarness.balanceOf(alice.addr), stakerStakedBalanceBefore - ONE_ETH_WORTH);

        // It decreases the staker's queued balance
        assertEq(stakingHarness.queuedBalanceOf(alice.addr), stakerQueuedBalanceBefore - ONE_ETH_WORTH);

        // It decreases the staking total supply
        assertEq(stakingHarness.totalSupply(), stakingTotalSupplyBefore - ONE_ETH_WORTH);

        // It does not update the checkpoint length
        assertEq(stakingHarness.checkpointsLength(alice.addr), stakingCheckpointLengthBefore);

        // It decreases the totalDeposits
        assertEq(stakingHarness.totalDeposited(), stakingTotalDepositsBefore - ONE_ETH_WORTH);

        // It decreases the totalQueuedShares
        assertEq(stakingHarness.totalQueuedShares(), stakingTotalQueuedSharesBefore - ONE_ETH_WORTH);

        // It updates the earliestValidIndex
        assertEq(stakingHarness.earliestValidIndex(alice.addr), 3);
    }

    function test_WhenTheyDoNotWaitForTheWithdrawalPeriodToPass()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenAStakerHasQueuedAWithdrawal(ONE_ETH_WORTH)
    {
        // It reverts
        vm.startPrank(alice.addr);
        vm.expectRevert(CheckPointNotYetReached.selector);
        stakingHarness.withdraw(ONE_ETH_WORTH, alice.addr, alice.addr);
        vm.stopPrank();
    }

    function test_WhenTheyDoNotQueueAWithdrawal()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
    {
        // It reverts
        vm.startPrank(alice.addr);
        vm.expectRevert(NoQueuedWithdrawals.selector);
        stakingHarness.withdraw(ONE_ETH_WORTH, alice.addr, alice.addr);
        vm.stopPrank();
    }

    function test_WhenTheyPreviouslyQueuedAndWithdrewFullyButDidNotQueueAgain()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenAStakerHasQueuedAWithdrawal(ONE_ETH_WORTH / 2)
        whenTheyWaitForTheWithdrawalPeriodToPass
    {
        // It reverts
        vm.startPrank(alice.addr);
        stakingHarness.withdraw(ONE_ETH_WORTH / 2, alice.addr, alice.addr);
        vm.expectRevert(InsufficientQueuedBalance.selector);
        stakingHarness.withdraw(ONE_ETH_WORTH / 2, alice.addr, alice.addr);
        vm.stopPrank();
    }
}
