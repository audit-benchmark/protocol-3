// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

interface IBurnable {
    function burnFrom(address account, uint256 amount) external;
    function balanceOf(address owner) external view returns (uint256);
}
