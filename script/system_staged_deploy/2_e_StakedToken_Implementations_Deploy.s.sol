// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { StateTransition } from "../../src/utils/StateTransition.sol";
import { BaseScript } from "../Base.s.sol";
import { StakedToken } from "../../src/Staking/StakedToken.sol";

contract ImplementationsDeployScript is BaseScript, StateTransition {
    function run() public broadcaster {
        address implAddress = address(new StakedToken());
        string memory deployments = "deployments";
        deployments = vm.serializeAddress(deployments, "stakedTokenImplAddress", implAddress);

        vm.writeJson(deployments, string.concat("script/system_staged_deploy/data/stakedTokenImplAddress.json"));
    }
}
