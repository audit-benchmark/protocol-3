// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { Factory } from "../../src/Factory/Factory.sol";
import { StateTransition } from "../../src/utils/StateTransition.sol";
import { BaseScript } from "../Base.s.sol";
import { console2 } from "lib/forge-std/src/console2.sol";

contract DummyDataScript is BaseScript, StateTransition {
    address internal factory;
    bytes32 internal salt;

    // EOAs.
    address internal alice;
    address internal bob;
    address internal charlie;
    uint256 internal aliceKey;
    uint256 internal bobKey;
    uint256 internal charlieKey;

    // Treasuries.
    address internal project1Treasury;
    address internal project2Treasury;

    // User safes.
    address internal aliceSafe;
    address internal bobSafe;
    address internal charlieSafe;

    // Staking contracts.
    address internal project1Staking;
    address internal project2Staking;

    function createTreasuries() internal {
        address[] memory bobSigner = new address[](2);
        bobSigner[0] = deployer;
        bobSigner[1] = bob;

        address[] memory aliceSigner = new address[](2);
        aliceSigner[0] = deployer;
        aliceSigner[1] = alice;

        project1Treasury = _deployTreasury(keccak256(abi.encode(salt, aliceSigner)), aliceSigner, 1, Factory(factory));
        console2.log("Project 1's treasury deployed to: %s", address(project1Treasury));

        project2Treasury = _deployTreasury(keccak256(abi.encode(salt, bobSigner)), bobSigner, 1, Factory(factory));
        console2.log("Project 2's treasury deployed to: %s", address(project2Treasury));
    }

    function createUsers() internal {
        address[] memory aliceSigner = new address[](1);
        aliceSigner[0] = alice;

        address[] memory bobSigner = new address[](1);
        bobSigner[0] = bob;

        address[] memory charlieSigner = new address[](1);
        charlieSigner[0] = charlie;

        aliceSafe = _deployUser(keccak256(abi.encode(salt, aliceSigner)), aliceSigner, 1, Factory(factory));
        console2.log("Alice's safe deployed to: %s", aliceSafe);

        bobSafe = _deployUser(keccak256(abi.encode(salt, bobSigner)), bobSigner, 1, Factory(factory));
        console2.log("Bob's safe deployed to: %s", bobSafe);

        charlieSafe = _deployUser(keccak256(abi.encode(salt, charlieSigner)), charlieSigner, 1, Factory(factory));
        console2.log("Charlie's safe deployed to: %s", charlieSafe);
    }

    function createStakingContracts() internal {
        project1Staking = _deployStaking(address(project1Treasury), Factory(factory));
        console2.log("Project 1's staking deployed to: %s", project1Staking);

        project2Staking = _deployStaking(address(project2Treasury), Factory(factory));
        console2.log("Project 2's staking deployed to: %s", project2Staking);
    }

    function run() public broadcaster {
        string memory factoryDeployment = vm.readFile("script/system_staged_deploy/data/Factory.json");
        factory = abi.decode(vm.parseJson(factoryDeployment, ".factory"), (address));

        string memory seed = vm.readFile("script/staging_scenarios/data/seed.json");
        salt = keccak256(vm.parseJson(seed, ".seed"));

        (alice, aliceKey) = deriveRememberKey({ mnemonic: mnemonic, index: 1 });
        (bob, bobKey) = deriveRememberKey({ mnemonic: mnemonic, index: 2 });
        (charlie, charlieKey) = deriveRememberKey({ mnemonic: mnemonic, index: 3 });

        createTreasuries();
        createUsers();
        createStakingContracts();

        string memory accounts = "accounts";
        vm.serializeAddress(accounts, "aliceAddress", alice);
        vm.serializeAddress(accounts, "bobAddress", bob);
        vm.serializeAddress(accounts, "charlieAddress", charlie);
        vm.serializeAddress(accounts, "aliceSafe", aliceSafe);
        vm.serializeAddress(accounts, "bobSafe", bobSafe);
        vm.serializeAddress(accounts, "charlieSafe", charlieSafe);
        vm.serializeAddress(accounts, "project1Treasury", project1Treasury);
        vm.serializeAddress(accounts, "project2Treasury", project2Treasury);
        vm.serializeAddress(accounts, "project1Staking", project1Staking);
        accounts = vm.serializeAddress(accounts, "project2Staking", project2Staking);

        vm.writeJson(accounts, string.concat("script/staging_scenarios/data/accounts.json"));
    }
}
