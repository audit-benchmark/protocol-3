// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { StakedToken } from "../../src/Staking/StakedToken.sol";
import { Registry } from "../../src/Factory/Registry.sol";
import { StateTransition } from "../../src/utils/StateTransition.sol";
import { BaseScript } from "../Base.s.sol";
import { console2 } from "lib/forge-std/src/console2.sol";
import { ISafe } from "../../src/Interfaces/ISafe.sol";

/* solhint-disable max-states-count */
contract Scenario2Script is BaseScript, StateTransition {
    address internal token;
    address internal registry;

    bytes32 internal salt;

    // EOAs.
    address internal alice;
    address internal bob;
    address internal charlie;
    uint256 internal aliceKey;
    uint256 internal bobKey;
    uint256 internal charlieKey;

    // Treasuries.
    ISafe internal project1Treasury;
    ISafe internal project2Treasury;

    // User safes.
    ISafe internal aliceSafe;
    ISafe internal bobSafe;
    ISafe internal charlieSafe;

    // Staking contracts.
    address internal project1Staking;
    address internal project2Staking;
    StakedToken internal stToken;

    function run() public broadcaster {
        string memory tokenJson = vm.readFile("script/system_staged_deploy/data/Token.json");
        token = abi.decode(vm.parseJson(tokenJson, ".tokenAddress"), (address));
        string memory seed = vm.readFile("script/staging_scenarios/data/seed.json");
        salt = keccak256(vm.parseJson(seed, ".seed"));

        string memory registryJson = vm.readFile("script/system_staged_deploy/data/RegistryAndStakedToken.json");
        registry = abi.decode(vm.parseJson(registryJson, ".registry"), (address));
        stToken = StakedToken(Registry(registry).stToken());

        string memory accountsJson = vm.readFile("script/staging_scenarios/data/accounts.json");
        project1Staking = abi.decode(vm.parseJson(accountsJson, ".project1Staking"), (address));
        project2Staking = abi.decode(vm.parseJson(accountsJson, ".project2Staking"), (address));
        project1Treasury = ISafe(abi.decode(vm.parseJson(accountsJson, ".project1Treasury"), (address)));
        project2Treasury = ISafe(abi.decode(vm.parseJson(accountsJson, ".project2Treasury"), (address)));
        aliceSafe = ISafe(abi.decode(vm.parseJson(accountsJson, ".aliceSafe"), (address)));
        bobSafe = ISafe(abi.decode(vm.parseJson(accountsJson, ".bobSafe"), (address)));
        charlieSafe = ISafe(abi.decode(vm.parseJson(accountsJson, ".charlieSafe"), (address)));

        (alice, aliceKey) = deriveRememberKey({ mnemonic: mnemonic, index: 1 });
        (bob, bobKey) = deriveRememberKey({ mnemonic: mnemonic, index: 2 });
        (charlie, charlieKey) = deriveRememberKey({ mnemonic: mnemonic, index: 3 });

        console2.log(stToken.balanceOf(address(aliceSafe)));
        console2.log(stToken.balanceOf(address(bobSafe)));

        _queueWithdraw(stToken, 50 ether, aliceSafe, project1Staking, aliceKey);
        _queueWithdraw(stToken, 100 ether, bobSafe, project1Staking, bobKey);
        _stakeDeposit(token, 50 ether, charlieSafe, project1Staking, charlieKey);
        _stakeDeposit(token, 50 ether, project1Treasury, project1Staking, aliceKey);

        _dump(
            project1Staking,
            project2Staking,
            address(project1Treasury),
            address(project2Treasury),
            address(aliceSafe),
            address(bobSafe),
            address(charlieSafe),
            "script/staging_scenarios/data/scenario_2_dump.json"
        );
    }
}
