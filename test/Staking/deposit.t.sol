pragma solidity 0.8.20;

import { SharedGivens } from "../SharedGivens.sol";

contract Deposit is SharedGivens {
    modifier whenTheAmountIsNotZeroAndTheRecipientIsNotTheZeroAddress() {
        _;
    }

    function test_WhenTheAmountIsNotZeroAndTheRecipientIsNotTheZeroAddress()
        external
        givenSystemIsDeployed
        givenAStakerAccountHasTokenToDeposit(alice.addr, ONE_ETH_WORTH)
        whenTheAmountIsNotZeroAndTheRecipientIsNotTheZeroAddress
    {
        // Chaching prev state.
        uint256 prevAliceStakingBalance = stakingHarness.balanceOf(alice.addr);
        uint256 prevAliceStakedTokenBalance = stakedToken.balanceOf(alice.addr);
        uint256 prevAliceTokenBalance = token.balanceOf(alice.addr);
        uint256 prevStakedTokenTotalSupply = stakedToken.totalSupply();
        uint256 prevStakingTotalSupply = stakingHarness.totalSupply();
        uint256 prevStakingTotalAssets = stakingHarness.totalAssets();
        uint256 prevTotalDeposits = stakingHarness.totalDeposited();
        uint256 prevMaxWithdrawal = stakingHarness.maxWithdraw(alice.addr);

        vm.startPrank(alice.addr);
        token.approve(address(stakingHarness), ONE_ETH_WORTH);

        // It should emit a `Deposit` event
        vm.expectEmit(true, true, true, true);
        emit Deposit(alice.addr, alice.addr, ONE_ETH_WORTH, ONE_ETH_WORTH);
        stakingHarness.deposit(ONE_ETH_WORTH, alice.addr);
        vm.stopPrank();

        // It should increase staker's `Staking` balance
        assertEq(prevAliceStakingBalance + ONE_ETH_WORTH, stakingHarness.balanceOf(alice.addr));

        // It should increase treasury's `stakedToken` balance
        assertEq(prevAliceStakedTokenBalance + ONE_ETH_WORTH, stakedToken.balanceOf(address(stakingHarness)));

        // It should decrease staker's `token` balance
        assertEq(prevAliceTokenBalance - ONE_ETH_WORTH, token.balanceOf(alice.addr));

            // It should increase `stakedToken` `totalSupply`
        assertEq(prevStakedTokenTotalSupply + ONE_ETH_WORTH, stakedToken.totalSupply());

        // It should increase `Staking` `totalSupply`
        assertEq(prevStakingTotalSupply + ONE_ETH_WORTH, stakingHarness.totalSupply());

        // It should increase `Staking` `totalAssets`
        assertEq(prevStakingTotalAssets + ONE_ETH_WORTH, stakingHarness.totalAssets());

        // It should increase `Staking` `totalDeposits`
        assertEq(prevTotalDeposits + ONE_ETH_WORTH, stakingHarness.totalDeposited());

        // It should increase `maxWithdrawal`
        assertEq(prevMaxWithdrawal + ONE_ETH_WORTH, stakingHarness.maxWithdraw(alice.addr));

        // It should not increase rewardDebt as no pull has occured
        assertEq(stakingHarness.exposed_rewardDebt(alice.addr), 0);
    }

    function test_WhenDepositingAfterAPullHasAlreadyOccured()
        external
        givenSystemIsDeployed
        givenAStakerAccountHasTokenToDeposit(alice.addr, ONE_ETH_WORTH * 2)
        givenAStakerAccountHasTokenToDeposit(address(distributor), ONE_ETH_WORTH * 5)
        whenTheAmountIsNotZeroAndTheRecipientIsNotTheZeroAddress
    {
        vm.startPrank(alice.addr);
        token.approve(address(stakingHarness), ONE_ETH_WORTH);
        stakingHarness.deposit(ONE_ETH_WORTH, alice.addr);

        assertEq(stakingHarness.exposed_rewardDebt(alice.addr), 0);

        bytes32[] memory proof = new bytes32[](1);
        stakingHarness.pullRewards(0, ONE_ETH_WORTH * 5, 0, proof);

        token.approve(address(stakingHarness), ONE_ETH_WORTH);
        stakingHarness.deposit(ONE_ETH_WORTH, alice.addr);
        vm.stopPrank();

        // It should increase the `rewardDebt` of the recipient
        assertEq(stakingHarness.exposed_rewardDebt(alice.addr), ONE_ETH_WORTH * 5);
    }

    function test_WhenDepositingBeforeAPullHasOccured()
        external
        givenSystemIsDeployed
        givenAStakerAccountHasTokenToDeposit(alice.addr, ONE_ETH_WORTH)
        whenTheAmountIsNotZeroAndTheRecipientIsNotTheZeroAddress
    {
        // It should not increase the `rewardDebt` of the recipient
        vm.startPrank(alice.addr);
        token.approve(address(stakingHarness), ONE_ETH_WORTH);
        stakingHarness.deposit(ONE_ETH_WORTH, alice.addr);
        vm.stopPrank();

        assertEq(stakingHarness.exposed_rewardDebt(alice.addr), 0);
    }

    function test_WhenTheRecipientIsTheZeroAddress()
        external
        givenSystemIsDeployed
        givenAStakerAccountHasTokenToDeposit(alice.addr, ONE_ETH_WORTH)
    {
        // It should revert with a `ZeroAddress` error
        vm.startPrank(alice.addr);
        token.approve(address(stakingHarness), ONE_ETH_WORTH);
        vm.expectRevert(ZeroAddress.selector);
        stakingHarness.deposit(ONE_ETH_WORTH, address(0));
        vm.stopPrank();
    }

    function test_WhenDepositingWithoutAllowance()
        external
        givenSystemIsDeployed
        givenAStakerAccountHasTokenToDeposit(alice.addr, ONE_ETH_WORTH)
    {
        // It should revert with a `TransferFromFailed` error
        vm.startPrank(alice.addr);
        vm.expectRevert(TransferFromFailed.selector);
        stakingHarness.deposit(ONE_ETH_WORTH, alice.addr);
        vm.stopPrank();
    }

    function test_WhenTheAmountIsZero()
        external
        givenSystemIsDeployed
        givenAStakerAccountHasTokenToDeposit(alice.addr, ONE_ETH_WORTH)
    {
        // It should NOT revert
        vm.startPrank(alice.addr);
        vm.expectEmit(true, true, true, true);
        emit Deposit(alice.addr, alice.addr, 0, 0);
        stakingHarness.deposit(0, alice.addr);
        vm.stopPrank();
    }

    function test_WhenDepositingWithoutToken() external givenSystemIsDeployed {
        // It should revert with a `TransferFromFailed` error
        vm.startPrank(alice.addr);
        vm.expectRevert(TransferFromFailed.selector);
        stakingHarness.deposit(ONE_ETH_WORTH, alice.addr);
        vm.stopPrank();
    }
}
