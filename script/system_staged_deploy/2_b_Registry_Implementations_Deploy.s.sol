// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { StateTransition } from "../../src/utils/StateTransition.sol";
import { BaseScript } from "../Base.s.sol";
import { Registry } from "../../src/Factory/Registry.sol";

contract ImplementationsDeployScript is BaseScript, StateTransition {
    function run() public broadcaster {
        address implAddress = address(new Registry());
        string memory deployments = "deployments";
        deployments = vm.serializeAddress(deployments, "registryImplAddress", implAddress);

        vm.writeJson(deployments, string.concat("script/system_staged_deploy/data/registryImplAddress.json"));
    }
}
