pragma solidity 0.8.20;

contract StakedTokenburnFrom {
    modifier whenSenderHasTheMINTER_ROLE() {
        _;
    }

    function test_WhenSenderHasTheMINTER_ROLE() external whenSenderHasTheMINTER_ROLE 
    /* solhint-disable-next-line no-empty-blocks */
    {
        // It should burn the specified amount from the account
    }

    function test_WhenTheAccountIsNotTheCaller() external whenSenderHasTheMINTER_ROLE 
    /* solhint-disable-next-line no-empty-blocks */
    {
        // It should decrease the allowance of the caller by the amount
    }

    function test_WhenSenderDoesNotHaveTheMINTER_ROLE() external 
    /* solhint-disable-next-line no-empty-blocks */
    {
        // It should revert with error
    }
}
