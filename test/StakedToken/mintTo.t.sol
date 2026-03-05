pragma solidity 0.8.20;

import { SharedGivens } from "../SharedGivens.sol";

contract StakedTokenMintTo is SharedGivens {
    function test_WhenSenderHasTheMINTER_ROLE() external givenSystemIsDeployed {
        vm.prank(aliceTreasury);
        (, address aliceStaking,) = registry.packages(aliceTreasury);
        uint256 aliceBalance = stakedToken.balanceOf(alice.addr);
        vm.prank(aliceStaking);
        stakedToken.mintTo(alice.addr, 100);

        // It should mint the specified amount to the account
        assertEq(aliceBalance + 100, stakedToken.balanceOf(alice.addr));
    }

    function test_WhenSenderDoesNotHaveTheMINTER_ROLE() external givenStakedTokenIsDeployed {
        vm.prank(alice.addr);
        vm.expectRevert(Unauthorized.selector);
        stakedToken.mintTo(alice.addr, 100);
    }
}
