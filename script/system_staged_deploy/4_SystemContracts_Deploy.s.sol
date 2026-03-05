// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { StateTransition } from "../../src/utils/StateTransition.sol";
import { Factory } from "../../src/Factory/Factory.sol";
import { Registry } from "../../src/Factory/Registry.sol";
import { BaseScript } from "../Base.s.sol";

contract SystemContractsDeployScript is BaseScript, StateTransition {
    function run() public broadcaster {
        // Read Factory address.
        string memory factoryJson = vm.readFile("script/system_staged_deploy/data/Factory.json");
        Factory factory = Factory(abi.decode(vm.parseJson(factoryJson, ".factory"), (address)));

        factory.deploySystemContracts();
        Registry registry = factory.registry();
        address stakedToken = registry.stToken();

        string memory deployments = "deployments";
        vm.serializeAddress(deployments, "stakedToken", stakedToken);
        deployments = vm.serializeAddress(deployments, "registry", address(registry));
        vm.writeJson(deployments, string.concat("script/system_staged_deploy/data/RegistryAndStakedToken.json"));
    }
}
