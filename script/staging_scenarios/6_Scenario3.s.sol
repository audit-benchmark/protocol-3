// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { StakedToken } from "../../src/Staking/StakedToken.sol";
import { Registry } from "../../src/Factory/Registry.sol";
import { Token } from "../../src/TokenToken/Token.sol";
import { Staking } from "../../src/Staking/Staking.sol";
import { StateTransition } from "../../src/utils/StateTransition.sol";
import { BaseScript } from "../Base.s.sol";
import { ISafe } from "../../src/Interfaces/ISafe.sol";

/* solhint-disable max-states-count */
contract Scenario3Script is BaseScript, StateTransition {
    address internal burnEscrow;
    address internal distributor;
    address internal token;
    address internal factory;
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

        string memory distributorJson = vm.readFile("script/system_staged_deploy/data/DistributorDeployment.json");
        distributor = abi.decode(vm.parseJson(distributorJson, ".distributor"), (address));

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

        string memory proofJson = vm.readFile("script/staging_scenarios/data/proof.json");
        (bytes32[] memory proof, uint256 rankAmount, uint256 stakeAmount) =
            _getProof(registry, proofJson, project2Staking);

        _withdraw(50 ether, aliceSafe, project1Staking, aliceKey);
        token.transfer(address(distributor), stakeAmount);
        _pullRewards(rankAmount, stakeAmount, 0, proof, Staking(project2Staking));
        _claimRewards(aliceSafe, project1Staking, aliceKey);
        _claimRewards(bobSafe, project1Staking, bobKey);
        _stakeDeposit(token, 50 ether, charlieSafe, project2Staking, charlieKey);
        _withdraw(50 ether, bobSafe, project1Staking, bobKey);

        _dump(
            project1Staking,
            project2Staking,
            address(project1Treasury),
            address(project2Treasury),
            address(aliceSafe),
            address(bobSafe),
            address(charlieSafe),
            "script/staging_scenarios/data/scenario_3_dump.json"
        );
    }
}
