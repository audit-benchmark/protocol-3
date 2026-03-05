// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { OwnableRoles } from "@solady/auth/OwnableRoles.sol";
import { ERC20VotesUpgradeable } from "@openzeppelin-upgradeable/token/ERC20/extensions/ERC20VotesUpgradeable.sol";
/* solhint-disable-next-line */
import { ERC20BurnableUpgradeable } from "@openzeppelin-upgradeable/token/ERC20/extensions/ERC20BurnableUpgradeable.sol";
/* solhint-disable-next-line */
import { ERC20Upgradeable } from "@openzeppelin-upgradeable/token/ERC20/ERC20Upgradeable.sol";
import { ISharedErrors } from "../Interfaces/ISharedErrors.sol";

contract StakedToken is OwnableRoles, ERC20VotesUpgradeable, ERC20BurnableUpgradeable {
    /* -------------------------------- Constants ------------------------------- */

    uint256 public constant MINTER_ROLE = 1; // 01 bitmap flag

    /* ------------------------------- Constructor ------------------------------ */

    constructor() {
        _disableInitializers();
    }

    function initialize() external initializer {
        _initializeOwner(msg.sender);
        __ERC20_init("Staked Token", "stToken");
    }

    /* -------------------------- ERC20 Implementations ------------------------- */

    function transfer(address, uint256) public pure override returns (bool) {
        revert ISharedErrors.NotImplemented();
    }

    function transferFrom(address, address, uint256) public pure override returns (bool) {
        revert ISharedErrors.NotImplemented();
    }

    function _update(
        address from,
        address to,
        uint256 value
    )
        internal
        virtual
        override(ERC20VotesUpgradeable, ERC20Upgradeable)
    {
        super._update(from, to, value);
    }

    /* ------------------------------- Mint / Burn ------------------------------ */

    function burnFrom(address account, uint256 value) public override {
        _checkRoles(MINTER_ROLE);
        if (account != msg.sender) _spendAllowance(account, msg.sender, value);
        _burn(account, value);
    }

    function mintTo(address account, uint256 value) public {
        _checkRoles(MINTER_ROLE);
        _mint(account, value);
    }

    /* ------------------------------- Role Admin ------------------------------- */

    function addMinter(address toAdd) external {
        _checkOwner();

        _grantRoles(toAdd, MINTER_ROLE);
    }

    function removeMinter(address toRemove) external {
        _checkOwner();

        _removeRoles(toRemove, MINTER_ROLE);
    }
}
