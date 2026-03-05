// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { Distributor } from "../src/Distributions/Distributor.sol";
import { BaseScript } from "./Base.s.sol";
import { console2 } from "lib/forge-std/src/console2.sol";

contract ReadDistributorScript is BaseScript {
    function run() public broadcaster {
        address distributorAddress = vm.envAddress("CONTRACT_ADDRESS");

        Distributor distributor = Distributor(distributorAddress);

        for (uint256 i = 0;; i++) {
            bytes32 root = distributor.merkleRoots(i);

            console2.log("Merkle root #%s:", i);
            console2.logBytes32(root);
        }
    }
}
