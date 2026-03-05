pragma solidity 0.8.20;

contract StakedTokenremoveMinter {
    function test_WhenSenderHasTheFACTORY_ROLE() external 
    /* solhint-disable-next-line no-empty-blocks */
    {
        // It should remove the MINTER_ROLE from the specified address
    }

    function test_WhenSenderDoesNotHaveTheFACTORY_ROLE() external 
    /* solhint-disable-next-line no-empty-blocks */
    {
        // It should revert with error
    }
}
