// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.20;

import { SharedGivens } from "../SharedGivens.sol";

contract ClaimRewards is SharedGivens {
    modifier whenTheStakerQueuesAWithdrawal(address staker, uint256 amount) {
        vm.startPrank(staker);
        stakedToken.approve(address(stakingHarness), amount);
        stakingHarness.queueWithdraw(amount, staker);
        vm.stopPrank();
        _;
    }

    function test_WhenTheStakerClaimsRewards()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenRewardsHaveBeenPulled
    {
        uint256 prevAliceBalance = token.balanceOf(alice.addr);

        // It emits a `LogClaimRewards` event
        vm.startPrank(alice.addr);
        vm.expectEmit(true, true, true, true);
        emit LogClaimRewards(alice.addr, ONE_ETH_WORTH);
        stakingHarness.claimRewards();
        vm.stopPrank();

        // It transfers the rewards to the staker
        assertEq(prevAliceBalance + ONE_ETH_WORTH, token.balanceOf(alice.addr));
    }

    function test_WhenSlashingOfHalfOccurs()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenRewardsHaveBeenPulled
    {
        vm.prank(stakingHarness.bountyManager());
        stakingHarness.slash(ONE_ETH_WORTH / 2);

        uint256 prevAliceBalance = token.balanceOf(alice.addr);

        vm.startPrank(alice.addr);
        stakingHarness.claimRewards();
        vm.stopPrank();

        // It has no effect on unclaimed rewards
        assertEq(prevAliceBalance + ONE_ETH_WORTH, token.balanceOf(alice.addr));
    }

    function test_WhenSlashingOfAllOccurs()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenRewardsHaveBeenPulled
    {
        vm.prank(stakingHarness.bountyManager());
        stakingHarness.slash(ONE_ETH_WORTH);

        uint256 prevAliceBalance = token.balanceOf(alice.addr);

        vm.startPrank(alice.addr);
        stakingHarness.claimRewards();
        vm.stopPrank();

        // It has no effect on unclaimed rewards
        assertEq(prevAliceBalance + ONE_ETH_WORTH, token.balanceOf(alice.addr));
    }

    function test_WhenAStakerDepositsAfterRewardsHaveBeenPulled()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenRewardsHaveBeenPulled
        givenAStakerHasDeposited(bob.addr, ONE_ETH_WORTH)
    {
        uint256 prevBobBalance = token.balanceOf(bob.addr);
        // It does not transfer rewards
        vm.startPrank(bob.addr);
        stakingHarness.claimRewards();
        vm.stopPrank();

        assertEq(prevBobBalance, token.balanceOf(bob.addr));
    }

    function test_WhenTheFirstStakerClaimsRewards()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenRewardsHaveBeenPulled
        whenTheStakerQueuesAWithdrawal(alice.addr, ONE_ETH_WORTH)
        givenAStakerHasDeposited(bob.addr, ONE_ETH_WORTH)
    {
        uint256 prevAliceBalance = token.balanceOf(alice.addr);

        vm.startPrank(alice.addr);
        stakingHarness.claimRewards();
        vm.stopPrank();

        // It transfers the rewards to the first staker
        assertEq(prevAliceBalance + ONE_ETH_WORTH, token.balanceOf(alice.addr));
    }

    function test_WhenTheSecondStakerClaimsRewards()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenRewardsHaveBeenPulled
        whenTheStakerQueuesAWithdrawal(alice.addr, ONE_ETH_WORTH)
        givenAStakerHasDeposited(bob.addr, ONE_ETH_WORTH)
    {
        uint256 prevBobBalance = token.balanceOf(bob.addr);
        // It does not transfer the rewards to the second staker
        vm.startPrank(bob.addr);
        stakingHarness.claimRewards();
        vm.stopPrank();

        assertEq(prevBobBalance, token.balanceOf(bob.addr));
    }

    function test_WhenNewRewardsArePulled()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenRewardsHaveBeenPulled
        whenTheStakerQueuesAWithdrawal(alice.addr, ONE_ETH_WORTH)
        givenAStakerHasDeposited(bob.addr, ONE_ETH_WORTH)
    {
        _pullRewards(ONE_ETH_WORTH * 2);

        // It allocates the rewards to the second staker only
        uint256 prevBobBalance = token.balanceOf(bob.addr);
        vm.startPrank(bob.addr);
        stakingHarness.claimRewards();
        vm.stopPrank();

        assertEq(prevBobBalance + ONE_ETH_WORTH, token.balanceOf(bob.addr));

        uint256 prevAliceBalance = token.balanceOf(alice.addr);

        vm.startPrank(alice.addr);
        stakingHarness.claimRewards();
        vm.stopPrank();

        assertEq(prevAliceBalance + ONE_ETH_WORTH, token.balanceOf(alice.addr));
    }

    modifier givenNoRewardsHaveBeenPulled() {
        _;
    }

    function test_WhenTheStakerAttemptsToClaimRewards()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenNoRewardsHaveBeenPulled
    {
        // It does not transfer anything when claimed
        uint256 prevAliceBalance = token.balanceOf(alice.addr);
        vm.startPrank(alice.addr);
        stakingHarness.claimRewards();
        vm.stopPrank();

        assertEq(prevAliceBalance, token.balanceOf(alice.addr));
    }

    function test_WhenShareIsNotEven()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, ONE_ETH_WORTH)
        givenAStakerHasDeposited(bob.addr, ONE_ETH_WORTH * 3)
        givenRewardsHaveBeenPulled
    {
        uint256 prevAliceBalance = token.balanceOf(alice.addr);
        vm.startPrank(alice.addr);
        stakingHarness.claimRewards();
        vm.stopPrank();

        // It gives Alice 1/4 of the rewards
        assertEq(prevAliceBalance + (ONE_ETH_WORTH / 4), token.balanceOf(alice.addr));

        uint256 prevBobBalance = token.balanceOf(bob.addr);
        vm.startPrank(bob.addr);
        stakingHarness.claimRewards();
        vm.stopPrank();

        // It gives Bob 3/4 of the rewards
        assertEq(prevBobBalance + (ONE_ETH_WORTH * 3 / 4), token.balanceOf(bob.addr));
    }
}
