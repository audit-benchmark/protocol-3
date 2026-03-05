// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { StateTransition } from "../../src/utils/StateTransition.sol";
import { BaseScript } from "../Base.s.sol";

contract FactoryDeployScript is BaseScript, StateTransition {
    Implementations internal implementations;

    function run() public broadcaster {
        // Read seed.
        string memory seed = vm.readFile("script/system_staged_deploy/data/seed.json");
        bytes32 salt = keccak256(vm.parseJson(seed, ".seed"));

        // Self as initial governor or from file.
        address initialGovenor = abi.decode(vm.parseJson(seed, ".deployKeyIsInitialGovernor"), (bool))
            ? deployer
            : abi.decode(vm.parseJson(seed, ".initialGovenor"), (address));

        // Read implementation addresses.
        string memory implementationsJson = vm.readFile("script/system_staged_deploy/data/stakingImplAddress.json");
        address stakingImplementation = abi.decode(vm.parseJson(implementationsJson, ".stakingImplAddress"), (address));
        /* solhint-disable-next-line max-line-length */
        implementationsJson = vm.readFile("script/system_staged_deploy/data/bountyImplAddress.json");
        address bountyImplementation = abi.decode(vm.parseJson(implementationsJson, ".bountyImplAddress"), (address));

        implementationsJson = vm.readFile("script/system_staged_deploy/data/stakedTokenImplAddress.json");
        address stTokenImplementation = abi.decode(vm.parseJson(implementationsJson, ".stakedTokenImplAddress"), (address));

        implementationsJson = vm.readFile("script/system_staged_deploy/data/registryImplAddress.json");
        address registryImplementation =
            abi.decode(vm.parseJson(implementationsJson, ".registryImplAddress"), (address));

        implementationsJson = vm.readFile("script/system_staged_deploy/data/factoryImplAddress.json");
        address factoryImplAddress = abi.decode(vm.parseJson(implementationsJson, ".factoryImplAddress"), (address));

        Implementations memory _implementations = Implementations({
            stakingImplementation: stakingImplementation,
            bountyImplementation: bountyImplementation,
            stTokenImplementation: stTokenImplementation,
            registryImplementation: registryImplementation,
            factoryImplAddress: factoryImplAddress
        });

        /* solhint-disable-next-line avoid-tx-origin */
        address factory = _deployFactory(salt, initialGovenor, _implementations);

        string memory deployments = "deployments";
        deployments = vm.serializeAddress(deployments, "factory", address(factory));

        vm.writeJson(deployments, string.concat("script/system_staged_deploy/data/Factory.json"));
    }
}
