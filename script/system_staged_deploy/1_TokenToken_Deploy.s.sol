// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { StateTransition } from "../../src/utils/StateTransition.sol";
import { BaseScript } from "../Base.s.sol";

contract TokenTokenDeployScript is BaseScript, StateTransition {
    function run() public broadcaster {
        string memory seed = vm.readFile("script/system_staged_deploy/data/seed.json");

        bytes32 salt = keccak256(vm.parseJson(seed, ".seed"));
        address tokenTreasuryMultisig = abi.decode(vm.parseJson(seed, ".tokenTreasuryMultisig"), (address));

        address token = _deployToken(salt, tokenTreasuryMultisig);

        string memory deployments = "deployments";
        deployments = vm.serializeAddress(deployments, "tokenAddress", token);

        vm.writeJson(deployments, string.concat("script/system_staged_deploy/data/Token.json"));
    }
}
