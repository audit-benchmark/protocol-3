// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { IBurnable } from "../Interfaces/IBurnable.sol";
import { IMintable } from "../Interfaces/IMintable.sol";

interface IStakedToken is IBurnable, IMintable {
    /* ------------------------------- Constructor ------------------------------ */

    function initialize() external;

    /* -------------------------- ERC20 Implementations ------------------------- */

    function name() external pure returns (string memory);

    function symbol() external pure returns (string memory);

    /* ------------------------------- Mint / Burn ------------------------------ */

    function burnFrom(address account, uint256 value) external;

    function mintTo(address account, uint256 value) external;

    /* ------------------------------- Role Admin ------------------------------- */

    function addMinter(address toAdd) external;

    function removeMinter(address toRemove) external;

    /* --------------------------- Staking Managment ------------------------------- */

    // a view into how many stakingLocations a user has
    function getUserStakingContracts(address user) external view returns (address[] memory);

    function votingPowerOf(address user) external view returns (uint256 votingPower);
}
