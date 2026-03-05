// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { StateTransition } from "../../src/utils/StateTransition.sol";
import { Factory } from "../../src/Factory/Factory.sol";
import { Registry } from "../../src/Factory/Registry.sol";
import { BaseScript } from "../Base.s.sol";
import { IRegistry } from "../../src/Interfaces/IRegistry.sol";

contract ConfigContractsScript is BaseScript, StateTransition {
    function run() public broadcaster {
        // Read ops deployer address.
        string memory seed = vm.readFile("script/system_staged_deploy/data/seed.json");
        address opsDeployer0 = abi.decode(vm.parseJson(seed, ".opsDeployer0"), (address));
        address opsDeployer1 = abi.decode(vm.parseJson(seed, ".opsDeployer1"), (address));
        uint128 range = abi.decode(vm.parseJson(seed, ".lockPeriod"), (uint128));

        // Read Factory address.
        string memory factoryJson = vm.readFile("script/system_staged_deploy/data/Factory.json");
        Factory factory = Factory(abi.decode(vm.parseJson(factoryJson, ".factory"), (address)));

        // Read registry address.
        string memory registryJson = vm.readFile("script/system_staged_deploy/data/RegistryAndStakedToken.json");
        Registry registry = Registry(abi.decode(vm.parseJson(registryJson, ".registry"), (address)));

        registry.grantRoles(opsDeployer0, factory.DEPLOYER_ROLE());
        registry.grantRoles(opsDeployer1, factory.DEPLOYER_ROLE());
        registry.setRange(IRegistry.VariableKey.WITHDRAWAL_DELAY_SECONDS, IRegistry.Range(range, range));
    }
}
