// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { Token } from "../../src/Token/Token.sol";
import { BaseScript } from "../Base.s.sol";

contract SendTokensScript is BaseScript {
    Token internal token;
    function run() public broadcaster {
        string memory deployments = vm.readFile("script/system_staged_deploy/data/Token.json");
        token = Token(abi.decode(vm.parseJson(deployments, ".tokenAddress"), (address)));

        string memory seed = vm.readFile("script/system_staged_deploy/data/seed.json");
        address opsDeployer0 = abi.decode(vm.parseJson(seed, ".opsDeployer0"), (address));
        address distributor = abi.decode(vm.parseJson(seed, ".distributorOwner"), (address));

        token.transfer(opsDeployer0, 100_000_000 ether);
        token.transfer(distributor, 100_000_000 ether);
    }
}
