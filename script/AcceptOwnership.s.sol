// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { Distributor } from "../src/Distributions/Distributor.sol";
import { BaseScript } from "./Base.s.sol";
import { console2 } from "lib/forge-std/src/console2.sol";

contract AcceptOwnershipScript is BaseScript {
    function run() public broadcaster {
        console2.log("Accepting ownership of distributor");

        address distributorAddress = vm.envAddress("CONTRACT_ADDRESS");

        Distributor distributor = Distributor(distributorAddress);

        console2.log("Distributor address: %s", address(distributor));
        console2.log("Sender: %s", msg.sender);

        address owner = distributor.owner();
        console2.log("Distributor owner: %s", owner);

        address pendingOwner = distributor.pendingOwner();
        console2.log("Distributor pending owner: %s", pendingOwner);

        console2.log("We are pending owner: %s", pendingOwner == address(msg.sender));

        distributor.acceptOwnership();
    }
}
