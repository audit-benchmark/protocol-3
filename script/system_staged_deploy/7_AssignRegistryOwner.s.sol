// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { StateTransition } from "../../src/utils/StateTransition.sol";
import { Registry } from "../../src/Factory/Registry.sol";
import { BaseScript } from "../Base.s.sol";

contract FactoryDeployScript is BaseScript, StateTransition {
    function run() public broadcaster {
        string memory seed = vm.readFile("script/system_staged_deploy/data/seed.json");
        address tokenTreasuryMultisig = abi.decode(vm.parseJson(seed, ".tokenTreasuryMultisig"), (address));

        // Read registry address.
        string memory registryJson = vm.readFile("script/system_staged_deploy/data/RegistryAndStakedToken.json");
        Registry registry = Registry(abi.decode(vm.parseJson(registryJson, ".registry"), (address)));

        registry.transferOwnership(tokenTreasuryMultisig);
    }
}
