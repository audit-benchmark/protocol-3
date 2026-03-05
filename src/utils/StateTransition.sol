// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { SafeTransferLib } from "@solady/utils/SafeTransferLib.sol";
import { StakedToken } from "../Staking/StakedToken.sol";
import { DeterministicDeployer } from "../DeployHelpers/DeterministicDeployer.sol";
/* solhint-disable no-unused-import */
import { Token } from "../Token/Token.sol";
import { BurnEscrow } from "../Token/BurnEscrow.sol";
/* solhint-enable no-unused-import */
import { Factory } from "../Factory/Factory.sol";
import { FactoryInitialImplementation } from "../Factory/FactoryInitialImplementation.sol";
import { Registry } from "../Factory/Registry.sol";
import { Staking } from "../Staking/Staking.sol";
import { Bounty } from "../Bounty/Bounty.sol";
import { MockVerifier } from "../../test/MockVerifier.sol";
import { Distributor } from "../Distributions/Distributor.sol";

contract StateTransition {
    struct Implementations {
        address factoryImplAddress;
        address stakingImplementation;
        address bountyImplementation;
        address stTokenImplementation;
        address registryImplementation;
    }

    function _deplolyStakedToken(bytes32 salt) internal returns (address) {
        return DeterministicDeployer._deploy(salt, type(StakedToken).creationCode, new bytes(0));
    }

    function _deployToken(bytes32 salt, address initialGovernor) internal returns (address) {
        return DeterministicDeployer._deploy(salt, type(Token).creationCode, abi.encode(initialGovernor));
    }

    function _deployImplementatons(
        bytes32 salt,
        address token,
        address initialGovernor
    )
        internal
        returns (Implementations memory)
    {
        return Implementations({
            factoryImplAddress: DeterministicDeployer._deployFactoryImpl(salt, token, initialGovernor),
            stakingImplementation: address(new Staking()),
            bountyImplementation: address(new Bounty()),
            stTokenImplementation: address(new StakedToken()),
            registryImplementation: address(new Registry())
        });
    }

    function _deployFactory(
        bytes32 salt,
        address initialGovernor,
        Implementations memory implementations
    )
        internal
        returns (address)
    {
        FactoryInitialImplementation initialFactory =
            FactoryInitialImplementation(DeterministicDeployer._deployFactoryProxy(salt, initialGovernor));

        // Connect impl to proxy.
        bytes memory data = abi.encodeWithSelector(
            Factory.setInitialImplementations.selector,
            implementations.stakingImplementation,
            implementations.bountyImplementation,
            implementations.stTokenImplementation,
            implementations.registryImplementation
        );

        initialFactory.upgradeToAndCall(implementations.factoryImplAddress, data);
        return address(initialFactory);
    }

    function _deployBurnEscrow(bytes32 salt, address token) internal returns (address) {
        return DeterministicDeployer._deploy(salt, type(BurnEscrow).creationCode, abi.encode(token));
    }

    function _deployDistributor(
        bytes32 salt,
        address token,
        address burnEscrow,
        address registry,
        address initialOwner
    )
        internal
        returns (address)
    {
        return DeterministicDeployer._deploy(
            salt, type(Distributor).creationCode, abi.encode(token, burnEscrow, registry, initialOwner)
        );
    }

    function _transferDistributorOwnership(address newOwner, Distributor distributor) internal {
        distributor.transferOwnership(newOwner);
    }

    function _deploySystemContracts(Factory factory, Registry registry) internal {
        factory.deploySystemContracts();
        registry = factory.registry();
    }

    function _setDeployerRole(address deployer, Factory factory, Registry registry) internal {
        registry.grantRoles(deployer, factory.DEPLOYER_ROLE());
    }

    function _deployTreasury(
        bytes32 salt,
        address[] memory signers,
        uint256 threshold,
        Factory factory
    )
        internal
        returns (address)
    {
        return factory.deployTreasurySafe(signers, threshold, uint256(salt));
    }

    function _deployUser(
        bytes32 salt,
        address[] memory signers,
        uint256 threshold,
        Factory factory
    )
        internal
        returns (address)
    {
        return factory.deployUserSafe(signers, threshold, uint256(salt));
    }

    function _deployMockDistributor(address token, Registry registry) internal returns (address) {
        address distributor = address(new MockVerifier(keccak256("anyhash"), token));
        registry.setStakingDistributor(address(distributor));
        return distributor;
    }

    function _deployStaking(address treasury, Factory factory) internal returns (address) {
        return factory.deployStaking(treasury);
    }

    function _publishMerkleRoot(bytes32 merkleRoot, uint256 epoch, Distributor distributor) internal {
        distributor.publishMerkleRoot(merkleRoot, epoch, 0);
    }

    function _sendToken(address to, uint256 amount, address token) internal {
        SafeTransferLib.safeTransfer(token, to, amount);
    }

    function _pullRankRewards(
        address _account,
        uint256 _rankAmount,
        uint256 _stakeAmount,
        uint256 _epoch,
        bytes32[] calldata _merkleProof,
        Distributor distributor
    )
        internal
        returns (uint256)
    {
        return distributor.pullRankRewards(_account, _rankAmount, _stakeAmount, _epoch, _merkleProof);
    }

    function _pullStakingRewards(
        address _account,
        uint256 _rankAmount,
        uint256 _stakeAmount,
        uint256 _epoch,
        bytes32[] calldata _merkleProof,
        Distributor distributor
    )
        internal
        returns (uint256)
    {
        return distributor.pullStakingRewards(_account, _rankAmount, _stakeAmount, _epoch, _merkleProof);
    }

    function _userDeposit(uint256 amount, address user, Staking staking, address token) internal returns (uint256) {
        SafeTransferLib.safeApprove(token, address(staking), amount);
        return staking.deposit(amount, user);
    }

    function _userQueueWithdraw(
        uint256 amount,
        address user,
        Staking staking,
        address stToken
    )
        internal
        returns (uint256)
    {
        SafeTransferLib.safeApprove(stToken, address(staking), amount);
        return staking.queueWithdraw(amount, user);
    }

    function _pullRewards(
        uint256 rankAmount,
        uint256 stakeAmount,
        uint256 epoch,
        bytes32[] memory proof,
        Staking staking
    )
        internal
        returns (uint256)
    {
        return staking.pullRewards(rankAmount, stakeAmount, epoch, proof);
    }

    function _claimRewards(Staking staking) internal returns (uint256) {
        return staking.claimRewards();
    }

    function _redeem(uint256 amount, address user, Staking staking) internal returns (uint256) {
        return staking.redeem(amount, user, user);
    }
}
