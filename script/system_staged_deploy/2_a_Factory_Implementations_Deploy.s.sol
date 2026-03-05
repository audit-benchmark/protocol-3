// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { StateTransition } from "../../src/utils/StateTransition.sol";
import { BaseScript } from "../Base.s.sol";
import { DeterministicDeployer } from "../../src/DeployHelpers/DeterministicDeployer.sol";

contract ImplementationsDeployScript is BaseScript, StateTransition {
    function run() public broadcaster {
        // Read seed.
        string memory seed = vm.readFile("script/system_staged_deploy/data/seed.json");
        bytes32 salt = keccak256(vm.parseJson(seed, ".seed"));

        // Self as initial governor or from file.
        address initialGovenor = abi.decode(vm.parseJson(seed, ".deployKeyIsInitialGovernor"), (bool))
            ? deployer
            : abi.decode(vm.parseJson(seed, ".initialGovenor"), (address));

        // Read token address.
        string memory tokenJson = vm.readFile("script/system_staged_deploy/data/Token.json");
        address token = abi.decode(vm.parseJson(tokenJson, ".tokenAddress"), (address));

        address implAddress = DeterministicDeployer._deployFactoryImpl(salt, token, initialGovenor);

        string memory deployments = "deployments";
        deployments = vm.serializeAddress(deployments, "factoryImplAddress", implAddress);

        vm.writeJson(deployments, string.concat("script/system_staged_deploy/data/factoryImplAddress.json"));
    }
}
