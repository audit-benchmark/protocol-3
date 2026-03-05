// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { BaseScript } from "../Base.s.sol";
import { console2 } from "lib/forge-std/src/console2.sol";

contract ConfirmAddressScript is BaseScript {
    function run() public {
        string memory empty = "";

        console2.log("Sender: %s", msg.sender);
        console2.log("Deployer: %s", deployer);
        /* solhint-disable-next-line avoid-tx-origin */
        console2.log("Tx Origin: %s", tx.origin);
        console2.log(vm.envOr("BASE_GOERLI_RPC", empty));
    }
}
