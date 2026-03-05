// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { Token } from "../../src/TokenToken/Token.sol";
import { Distributor } from "../../src/Distributions/Distributor.sol";
import { Staking } from "../../src/Staking/Staking.sol";
import { StateTransition } from "../../src/utils/StateTransition.sol";
import { Registry } from "../../src/Factory/Registry.sol";
import { BaseScript } from "../Base.s.sol";
import { ISafe } from "../../src/Interfaces/ISafe.sol";

/* solhint-disable max-states-count */
contract PublishRootScript is BaseScript, StateTransition {
    Distributor internal distributor;
    Token internal token;
    bytes32 internal root;
    Registry internal registry;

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

    function run() public broadcaster {
        string memory tokenJson = vm.readFile("script/system_staged_deploy/data/Token.json");
        token = Token(abi.decode(vm.parseJson(tokenJson, ".tokenAddress"), (address)));

        string memory distributorJson = vm.readFile("script/system_staged_deploy/data/DistributorDeployment.json");
        distributor = Distributor(abi.decode(vm.parseJson(distributorJson, ".distributor"), (address)));

        string memory registryJson = vm.readFile("script/system_staged_deploy/data/RegistryAndStakedToken.json");
        registry = Registry(abi.decode(vm.parseJson(registryJson, ".registry"), (address)));

        string memory rootJson = vm.readFile("script/staging_scenarios/data/root.json");
        root = abi.decode(vm.parseJson(rootJson, ".[0].root"), (bytes32));

        string memory accountsJson = vm.readFile("script/staging_scenarios/data/accounts.json");
        project1Staking = abi.decode(vm.parseJson(accountsJson, ".project1Staking"), (address));
        project2Staking = abi.decode(vm.parseJson(accountsJson, ".project2Staking"), (address));
        project1Treasury = ISafe(abi.decode(vm.parseJson(accountsJson, ".project1Treasury"), (address)));
        project2Treasury = ISafe(abi.decode(vm.parseJson(accountsJson, ".project2Treasury"), (address)));
        aliceSafe = ISafe(abi.decode(vm.parseJson(accountsJson, ".aliceSafe"), (address)));
        bobSafe = ISafe(abi.decode(vm.parseJson(accountsJson, ".bobSafe"), (address)));
        charlieSafe = ISafe(abi.decode(vm.parseJson(accountsJson, ".charlieSafe"), (address)));

        // token.transfer(address(distributor), 100_000 ether);
        _publishMerkleRoot(root, 0, distributor);

        string memory proofJson = vm.readFile("script/staging_scenarios/data/proof.json");
        (bytes32[] memory proof, uint256 rankAmount, uint256 stakeAmount) =
            _getProof(address(registry), proofJson, project1Staking);

        token.transfer(address(distributor), stakeAmount);

        _pullRewards(rankAmount, stakeAmount, 0, proof, Staking(project1Staking));

        _dump(
            project1Staking,
            project2Staking,
            address(project1Treasury),
            address(project2Treasury),
            address(aliceSafe),
            address(bobSafe),
            address(charlieSafe),
            "script/staging_scenarios/data/publishRoot_dump.json"
        );
    }
}
