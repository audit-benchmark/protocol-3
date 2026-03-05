// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

interface IMintable {
    function mintTo(address account, uint256 amount) external;
}
