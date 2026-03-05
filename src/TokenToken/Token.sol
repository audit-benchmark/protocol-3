// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { ERC20Votes } from "@openzeppelin/token/ERC20/extensions/ERC20Votes.sol";
/* solhint-disable no-unused-import */
import { EIP712 } from "@openzeppelin/utils/cryptography/EIP712.sol";
import { ERC20 } from "@openzeppelin/token/ERC20/ERC20.sol";
/* solhint-enable no-unused-import */
import { ERC20Burnable } from "@openzeppelin/token/ERC20/extensions/ERC20Burnable.sol";

contract Token is ERC20Votes, ERC20Burnable {
    /* ------------------------------- Constructor ------------------------------ */

    constructor(address initialGovernor_) ERC20("Token Token", "TT") EIP712("Token Token", "1") {
        _mint(initialGovernor_, 10_000_000_000 ether);
    }

    function _update(address from, address to, uint256 value) internal virtual override(ERC20Votes, ERC20) {
        super._update(from, to, value);
    }
}
