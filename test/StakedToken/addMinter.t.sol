pragma solidity 0.8.20;

contract StakedTokenaddMinter {
    function test_WhenSenderHasTheFACTORY_ROLE() external 
    /* solhint-disable-next-line no-empty-blocks */
    {
        // It should grant the MINTER_ROLE to the specified address
    }

    function test_WhenSenderDoesNotHaveTheFACTORY_ROLE() external 
    /* solhint-disable-next-line no-empty-blocks */
    {
        // It should revert with error
    }
}
