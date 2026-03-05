// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { Distributor } from "../../src/Distributions/Distributor.sol";
import { Registry } from "../../src/Factory/Registry.sol";
import { StateTransition } from "../../src/utils/StateTransition.sol";
import { BaseScript } from "../Base.s.sol";

contract DeployDistributorScript is BaseScript, StateTransition {
    function run() public broadcaster {
        // Read seed.
        string memory seed = vm.readFile("script/system_staged_deploy/data/seed.json");
        bytes32 salt = keccak256(vm.parseJson(seed, ".seed"));

        // Self as initial governor or from file.
        address initialGovenor = abi.decode(vm.parseJson(seed, ".deployKeyIsInitialGovernor"), (bool))
            ? deployer
            : abi.decode(vm.parseJson(seed, ".initialGovenor"), (address));

        address distributorOwner = abi.decode(vm.parseJson(seed, ".distributorOwner"), (address));

        // Read token address.
        string memory deployments = vm.readFile("script/system_staged_deploy/data/Token.json");
        address token = abi.decode(vm.parseJson(deployments, ".tokenAddress"), (address));

        // Read registry address.
        deployments = vm.readFile("script/system_staged_deploy/data/RegistryAndStakedToken.json");
        address registry = abi.decode(vm.parseJson(deployments, ".registry"), (address));

        // Deploy burn escrow and distributor.
        address burnEscrow = _deployBurnEscrow(salt, token);
        address distributorAddress = _deployDistributor(salt, token, burnEscrow, registry, initialGovenor);

        if (distributorOwner != address(0)) {
            _transferDistributorOwnership(distributorOwner, Distributor(distributorAddress));
        }

        Registry(registry).setStakingDistributor(distributorAddress);
        Registry(registry).setTokenRankDistributor(distributorAddress);

        string memory distributorDeployment = "deployments";
        vm.serializeAddress(distributorDeployment, "burnEscrow", burnEscrow);
        vm.serializeAddress(distributorDeployment, "distributor", distributorAddress);
        distributorDeployment = vm.serializeAddress(
            distributorDeployment, "currentDistributorOwner", Distributor(distributorAddress).owner()
        );

        vm.writeJson(
            distributorDeployment, string.concat("script/system_staged_deploy/data/DistributorDeployment.json")
        );
    }
}
