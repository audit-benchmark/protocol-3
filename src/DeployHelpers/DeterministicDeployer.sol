// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

/* solhint-disable no-unused-import */
import { ERC1967Proxy } from "@openzeppelin/proxy/ERC1967/ERC1967Proxy.sol";
import { Factory } from "../Factory/Factory.sol";
import { FactoryInitialImplementation } from "../Factory/FactoryInitialImplementation.sol";
/* solhint-enable no-unused-import */

library DeterministicDeployer {
    error DeploymentFailed();

    address internal constant SAFE_SINGLETON_FACTORY = 0x914d7Fec6aaC8cd542e72Bca78B30650d45643d7;
    address internal constant SAFE_SINGLETON = 0x29fcB43b46531BcA003ddC8FCB67FFE91900C762;
    address internal constant COMPATABILITY_FALLBACK_HANDLER = 0xfd0732Dc9E303f09fCEf3a7388Ad10A83459Ec99;
    address internal constant SAFE_FACTORY = 0x4e1DCf7AD4e460CfD30791CCC4F9c8a4f820ec67;

    function _deployFactoryProxy(bytes32 salt, address initialOwner) internal returns (address) {
        // Deploy initial implementation.
        bytes memory bytecode = type(FactoryInitialImplementation).creationCode;
        address initialImplementation = DeterministicDeployer._deploy(salt, bytecode, abi.encode(initialOwner));
        // Deploy proxy.
        bytes memory constructorArgs = abi.encode(initialImplementation, new bytes(0));
        return DeterministicDeployer._deployProxy(salt, constructorArgs);
    }

    function _deployFactoryImpl(bytes32 salt, address protocol_, address initialGovernor_) internal returns (address) {
        // Deploy actual implementation.
        bytes memory bytecode = type(Factory).creationCode;
        bytes memory constructorArgs =
            abi.encode(protocol_, initialGovernor_, SAFE_FACTORY, SAFE_SINGLETON, COMPATABILITY_FALLBACK_HANDLER);
        return DeterministicDeployer._deploy(salt, bytecode, constructorArgs);
    }

    function _deploy(
        bytes32 salt,
        bytes memory creationCode,
        bytes memory constrcutorArgs
    )
        internal
        returns (address)
    {
        bytes memory payload = abi.encodePacked(salt, creationCode, constrcutorArgs);
        (bool success, bytes memory res) = SAFE_SINGLETON_FACTORY.call{ value: 0 }(payload);
        if (!success) {
            revert DeploymentFailed();
        }
        address decoded = abi.decode(abi.encodePacked(bytes12(0), res), (address));
        return address(uint160(decoded));
    }

    function _deployProxy(bytes32 salt, bytes memory constrcutorArgs) internal returns (address) {
        bytes memory bytecode = type(ERC1967Proxy).creationCode;
        address res = DeterministicDeployer._deploy(salt, bytecode, constrcutorArgs);
        return res;
    }
}
