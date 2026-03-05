// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { StateTransition } from "../../src/utils/StateTransition.sol";
import { BaseScript } from "../Base.s.sol";
import { Bounty } from "../../src/Bounty/Bounty.sol";

contract ImplementationsDeployScript is BaseScript, StateTransition {
    function run() public broadcaster {
        address implAddress = address(new Bounty());
        string memory deployments = "deployments";
        deployments = vm.serializeAddress(deployments, "bountyImplAddress", implAddress);

        vm.writeJson(deployments, string.concat("script/system_staged_deploy/data/bountyImplAddress.json"));
    }
}
