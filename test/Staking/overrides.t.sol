// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.20;

import { SharedGivens } from "../SharedGivens.sol";

contract Overrides is SharedGivens {
    function test_ShouldReventWhenCallingStakingMint() external givenSystemIsDeployed {
        // It should revent when calling Staking mint
        vm.expectRevert(NotImplemented.selector);
        stakingHarness.mint(ONE_ETH_WORTH, alice.addr);
    }

    modifier givenAStakerHasABalanceOfStTokenTokens(address staker, uint256 amount) {
        deal(address(stakedToken), staker, amount, true);
        _;
    }

    function test_WhenCallingStakingTransferFrom()
        external
        givenSystemIsDeployed
        givenAStakerHasABalanceOfLpTokens(alice.addr, ONE_ETH_WORTH)
    /* solhint-disable no-empty-blocks */
    {
        // It should revent
        // vm.startPrank(alice.addr);
        // vm.expectRevert(NotImplemented.selector);
        // stakingHarness.transferFrom(alice.addr, bob.addr, ONE_ETH_WORTH);
        // vm.stopPrank();
    }

    function test_WhenCallingStakingTransfer()
        external
        givenSystemIsDeployed
        givenAStakerHasABalanceOfLpTokens(alice.addr, ONE_ETH_WORTH)
    {
        // It should revent
        // vm.startPrank(alice.addr);
        // vm.expectRevert(NotImplemented.selector);
        // stakingHarness.transfer(bob.addr, ONE_ETH_WORTH);
        // vm.stopPrank();
    }

    function test_WhenCallingStakingTransferFrom()
        external
        givenSystemIsDeployed
        givenAStakerHasABalanceOfStTokenTokens(alice.addr, ONE_ETH_WORTH)
    {
        // It should revent
        // vm.startPrank(alice.addr);
        // vm.expectRevert(NotImplemented.selector);
        // stakedToken.transferFrom(alice.addr, bob.addr, ONE_ETH_WORTH);
        // vm.stopPrank();
    }
    /* solhint-enable no-empty-blocks */

    function test_WhenCallingStTokenTransfer()
        external
        givenSystemIsDeployed
        givenAStakerHasABalanceOfStTokenTokens(alice.addr, ONE_ETH_WORTH)
    {
        // It should revent
        vm.startPrank(alice.addr);
        vm.expectRevert(NotImplemented.selector);
        stakedToken.transfer(bob.addr, ONE_ETH_WORTH);
        vm.stopPrank();
    }

    modifier givenACallerDoesNotHaveTheMinterRole() {
        _;
    }

    function test_WhenCallingStTokenMintTo() external givenSystemIsDeployed givenACallerDoesNotHaveTheMinterRole {
        // It should revert
        vm.startPrank(alice.addr);
        vm.expectRevert(Unauthorized.selector);
        stakedToken.mintTo(alice.addr, ONE_ETH_WORTH);
        vm.stopPrank();
    }
}
