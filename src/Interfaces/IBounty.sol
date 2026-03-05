// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { IStaking } from "./IStaking.sol";
import { Registry } from "../Factory/Registry.sol";

interface IBounty {
    function initialize(address _tokenToken, address _treasury, IStaking _staking, Registry _registry) external;
}
