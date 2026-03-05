// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { Token } from "./Token.sol";

contract BurnEscrow {
    /* --------------------------------- Events --------------------------------- */

    event LogEscrowBurn(uint256 amount);
    event LogBurnSkipped(uint256 lastBurn);

    /* -------------------------------- Constants ------------------------------- */

    uint256 public constant BURN_INTERVAL = 30 days;
    Token public immutable token;

    /* --------------------------------- Storage -------------------------------- */

    uint256 public lastBurn;

    /* ------------------------------- Constructor ------------------------------ */
    constructor(address token_) {
        lastBurn = block.timestamp;
        token = Token(token_);
    }

    /* ----------------------------- Owner Functions ---------------------------- */

    /// @notice Burns all Token in this contract. Anyone may call. Silently fails if 30 days has not passed.
    function burn() external {
        if (block.timestamp - lastBurn > BURN_INTERVAL) {
            // Set last burn to now.
            lastBurn = block.timestamp;

            // Burn Token
            uint256 balance = token.balanceOf(address(this));
            token.burn(balance);

            // Log burn.
            emit LogEscrowBurn(balance);
        } else {
            // Log attempt.
            emit LogBurnSkipped(lastBurn);
        }
    }
}
