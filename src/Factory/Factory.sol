// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { IBeacon } from "@openzeppelin/proxy/beacon/IBeacon.sol";
import { BeaconProxy } from "@openzeppelin/proxy/beacon/BeaconProxy.sol";
import { Create2 } from "@openzeppelin/utils/Create2.sol";
import { Initializable } from "@openzeppelin-upgradeable/proxy/utils/Initializable.sol";
import { UUPSUpgradeable } from "@openzeppelin/proxy/utils/UUPSUpgradeable.sol";
import { ISharedErrors } from "../Interfaces/ISharedErrors.sol";
import { Registry } from "./Registry.sol";
import { IStakedToken } from "../Interfaces/IStakedToken.sol";
import { IStaking } from "../Interfaces/IStaking.sol";
import { IBounty } from "../Interfaces/IBounty.sol";
import { Reporter } from "../Bounty/Reporter.sol";

interface ISafe {
    function setup(
        address[] calldata _owners,
        uint256 _threshold,
        address to,
        bytes calldata data,
        address fallbackHandler,
        address paymentToken,
        uint256 payment,
        address payable paymentReceiver
    )
        external;
}

interface ISafeProxyFactory {
    function createProxyWithNonce(
        address _singleton,
        bytes memory _initializer,
        uint256 saltNonce
    )
        external
        returns (address proxy);
}

contract Factory is IBeacon, Initializable, UUPSUpgradeable {
    /* ---------------------------------- Types --------------------------------- */

    enum Implementation {
        Staking,
        Bounty,
        StToken,
        Registry
    }

    /* -------------------------------- Constants ------------------------------- */

    uint256 public constant DEPLOYER_ROLE = 4; // 100 bitmap flag
    ISafeProxyFactory public immutable safeProxyFactory;
    address public immutable safeSingleton;
    address public immutable compatabilityFallbackHandler;
    address public immutable initialGovernor;
    bytes32 public immutable initialSalt;
    address public immutable token;

    /* --------------------------------- Storage -------------------------------- */

    Registry public registry;
    address[] public implementations;
    mapping(address proxyAddress => uint256 implementationIndex) public implementationIndexs;

    /* --------------------------------- Events --------------------------------- */

    event LogImplementationSet(
        uint256 indexed implementation, address indexed oldImplementation, address indexed newImplementation
    );

    /* ------------------------------- Constructor ------------------------------ */
    constructor(
        address token_,
        address initialGovernor_,
        address safeProxyFactory_,
        address safeSingleton_,
        address compatabilityFallbackHandler_
    ) {
        // Token.
        token = token_;

        // Initial roles.
        initialGovernor = initialGovernor_;

        // Salt.
        initialSalt = keccak256(abi.encodePacked(initialGovernor_));

        // External.
        safeProxyFactory = ISafeProxyFactory(safeProxyFactory_);
        safeSingleton = safeSingleton_;
        compatabilityFallbackHandler = compatabilityFallbackHandler_;
    }

    function setInitialImplementations(
        address stakingImplementation_,
        address bountyImplementation_,
        address stTokenImplementation_,
        address registryImplementation_
    )
        public
        initializer
    {
        // Check auth.
        if (msg.sender != initialGovernor) revert ISharedErrors.NotAuthorized();

        // Initial implementations.
        implementations.push(stakingImplementation_);
        implementations.push(bountyImplementation_);
        implementations.push(stTokenImplementation_);
        implementations.push(registryImplementation_);

        emit LogImplementationSet(0, address(0), stakingImplementation_);
        emit LogImplementationSet(1, address(0), bountyImplementation_);
        emit LogImplementationSet(2, address(0), stTokenImplementation_);
        emit LogImplementationSet(3, address(0), registryImplementation_);
    }

    /* --------------------------------- IBeacon -------------------------------- */

    function implementation() external view override returns (address) {
        // Two reads to conform to spec.
        uint256 implementationIndex = implementationIndexs[msg.sender];
        return implementations[implementationIndex];
    }

    /* ----------------------------- InitialGovernor ---------------------------- */

    /// @notice only to be called on Base mainnet or testnet. Factory may still be used on other networks for the
    /// purpose of deploying same safe addresses on multiple networks.
    function deploySystemContracts() external {
        // Check auth.
        if (msg.sender != initialGovernor) revert ISharedErrors.NotAuthorized();

        // Deploy stToken.
        address stToken = _deployStakedToken();

        // Deploy registry.
        registry = Registry(_deployRegistry(token, stToken));
    }

    /// @notice only to be called on networks other than Base mainnet or testnet.
    function deployRegistryOnly() external {
        // Check auth.
        if (msg.sender != initialGovernor) revert ISharedErrors.NotAuthorized();

        // Deploy registry.
        registry = Registry(_deployRegistry(address(0), address(0)));
    }

    function deployReporterNFT() external {
        // Assume registry is deployed.
        if (address(registry) == address(0)) revert ISharedErrors.MissingDeployment();
        // Check auth.
        if (msg.sender != registry.owner()) revert ISharedErrors.NotAuthorized();

        // Deploy Reporter.
        address reporter = address(new Reporter{ salt: keccak256(abi.encodePacked(address(this))) }(initialGovernor));

        registry.setReporter(address(reporter));
    }

    /* -------------------------- Governance Functions -------------------------- */

    function setStakingImplementation(address newImplementation) external {
        _setImplementation(uint256(Implementation.Staking), newImplementation);
    }

    function setBountyImplementation(address newImplementation) external {
        _setImplementation(uint256(Implementation.Bounty), newImplementation);
    }

    function setStTokenImplementation(address newImplementation) external {
        _setImplementation(uint256(Implementation.StToken), newImplementation);
    }

    function setRegistryImplementation(address newImplementation) external {
        _setImplementation(uint256(Implementation.Registry), newImplementation);
    }

    function setImplementation(uint256 implementationIndex, address newImplementation) external {
        // Use dedicated setBounty, setStaking, setStToken, registry function.
        if (implementationIndex < 4) revert ISharedErrors.OutOfBounds();

        _setImplementation(implementationIndex, newImplementation);
    }

    function addImplementation(address newImplementation) external {
        // Check auth.
        _checkRegistryOwner(msg.sender);

        // Validate input.
        if (newImplementation == address(0)) revert ISharedErrors.ZeroAddress();

        // Add and log.
        implementations.push(newImplementation);

        emit LogImplementationSet(implementations.length - 1, address(0), newImplementation);
    }

    /* ---------------------------- Deploy Functions ---------------------------- */

    /// @notice Deploys a new safe and registers it with the registry. Only callable by DEPLOYER_ROLE.
    /// @param initialSigners The initial signers of the safe.
    /// @param m The number of signatures required to execute a transaction.
    /// @param salt The salt used for determinist address.
    function deployTreasurySafe(
        address[] calldata initialSigners,
        uint256 m,
        uint256 salt
    )
        external
        returns (address)
    {
        // Check auth.
        _checkAnyRole(msg.sender, DEPLOYER_ROLE);

        address treasurySafe = _deploySafe(initialSigners, m, salt);

        // Update registry.
        registry.addTreasury(treasurySafe);

        // No Log as registry handles.
        return treasurySafe;
    }

    /// @notice Deploys a new safe and registers it with the registry. Only callable by DEPLOYER_ROLE.
    /// @param initialSigners The initial signers of the safe.
    /// @param m The number of signatures required to execute a transaction.
    /// @param salt The salt used for determinist address.
    function deployUserSafe(address[] calldata initialSigners, uint256 m, uint256 salt) external returns (address) {
        // Check auth.
        _checkAnyRole(msg.sender, DEPLOYER_ROLE);

        address userSafe = _deploySafe(initialSigners, m, salt);

        // Update registry.
        registry.addUser(userSafe);

        // No Log as registry handles.
        return userSafe;
    }

    function deployStaking(address treasury) external returns (address) {
        // Check auth.
        _checkAnyRole(msg.sender, DEPLOYER_ROLE);

        // Validate input.
        if (treasury == address(0)) revert ISharedErrors.ZeroAddress();

        // Check registry.
        (bool registered,,) = registry.packages(treasury);
        if (!registered) revert ISharedErrors.NotRegistered();

        // Token Checks.
        address registeredToken = registry.token();
        address stToken = registry.stToken();
        if (registeredToken == address(0)) revert ISharedErrors.NotRegistered();
        if (stToken == address(0)) revert ISharedErrors.NotRegistered();

        // Deploy Proxy.
        bytes memory _initializer = abi.encodeWithSelector(
            IStaking.initialize.selector,
            registeredToken,
            stToken,
            address(registry),
            "TOKEN_Accounting_Token",
            "accounting_token",
            treasury
        );

        address staking =
            _deployProxyAndBeaconResolveFromTreasury(_initializer, uint256(Implementation.Staking), treasury);

        // Update registry.
        registry.addStaking(treasury, staking);

        // Grant minting permission.
        IStakedToken(registry.stToken()).addMinter(staking);

        // No Log as registry handles.

        return staking;
    }

    function deployBounty(address treasury) external returns (address) {
        // Check auth.
        _checkAnyRole(msg.sender, DEPLOYER_ROLE);

        // Ensure reporter is deployed.
        if (address(registry) == address(0)) revert ISharedErrors.MissingDeployment();
        Reporter reporter = Reporter(registry.reporter());
        if (registry.reporter() == address(0)) revert ISharedErrors.MissingDeployment();

        // Check registry.
        (bool registered, address staking, address bounty) = registry.packages(treasury);
        if (!registered) revert ISharedErrors.NotRegistered();
        if (staking == address(0)) revert ISharedErrors.MissingDeployment();
        if (bounty != address(0)) revert ISharedErrors.AlreadyRegistered();

        // Prepare Proxy Data
        bytes memory _initializer =
            abi.encodeWithSelector(IBounty.initialize.selector, registry.token(), treasury, staking, registry);
        bounty = _deployProxyAndBeaconResolveFromTreasury(_initializer, uint256(Implementation.Bounty), treasury);

        // Update registry.
        registry.addBounty(treasury, address(bounty));

        // Grant minting permission.
        reporter.grantRole(reporter.MINTER_ROLE(), bounty);

        // No Log as registry handles.

        return bounty;
    }

    /* ------------------------------ Public Utils ------------------------------ */

    function getPredictedAddress(bytes memory _initializer) public view returns (address) {
        return getPredictedAddress(initialSalt, _initializer);
    }

    function getPredictedAddress(bytes32 salt, bytes memory _initializer) public view returns (address) {
        bytes32 bytecodeHash =
            keccak256(abi.encodePacked(type(BeaconProxy).creationCode, abi.encode(address(this), _initializer)));

        return Create2.computeAddress(salt, bytecodeHash);
    }

    function getPredictedAddress(
        address treasury,
        bytes memory _initializer
    )
        public
        view
        returns (bytes32 salt, address predictedAddress)
    {
        salt = keccak256(abi.encodePacked(treasury, _initializer));
        predictedAddress = getPredictedAddress(salt, _initializer);
    }

    /* -------------------------------- Internal -------------------------------- */

    function _authorizeUpgrade(address) internal view override {
        // Check auth.
        _checkRegistryOwner(msg.sender);
    }

    function _deploySafe(address[] calldata initialSigners, uint256 m, uint256 salt) internal returns (address) {
        // Validate input.
        if (m == 0) revert ISharedErrors.OutOfBounds();
        if (m > initialSigners.length) revert ISharedErrors.OutOfBounds();
        // no check for initialSigners.length == 0, as m cannot be 0 and m cannot be > initialSigners.length, therefore
        // initialSigners.length is already certain to not be 0.
        for (uint256 i = 0; i < initialSigners.length;) {
            if (initialSigners[i] == address(0)) revert ISharedErrors.ZeroAddress();

            unchecked {
                i++;
            }
        }

        // Deploy.
        bytes memory _initializer = abi.encodeWithSelector(
            ISafe.setup.selector,
            initialSigners,
            m,
            address(0), // Delegate call `to`
            address(0), // Delegate call `data`
            compatabilityFallbackHandler, // `fallbackHandler`
            address(0), // `paymentToken`
            address(0), // `payment`
            address(0) // `paymentReceiver`
        );
        return address(safeProxyFactory.createProxyWithNonce(safeSingleton, _initializer, salt));
    }

    function _deployProxyAndBeaconResolve(
        bytes memory _initializer,
        uint256 resolverIdx
    )
        internal
        returns (address deployed)
    {
        address predicted = getPredictedAddress(_initializer);

        // Register proxy with beacon.
        _addBeaconResolver(predicted, resolverIdx);

        // Deploy Proxy.
        deployed = _deployWithBeacon(_initializer);
        assert(deployed == predicted);
    }

    function _deployProxyAndBeaconResolveFromTreasury(
        bytes memory _initializer,
        uint256 resolverIdx,
        address treasury
    )
        internal
        returns (address deployed)
    {
        (bytes32 salt, address predicted) = getPredictedAddress(treasury, _initializer);

        // Register proxy with beacon.
        _addBeaconResolver(predicted, resolverIdx);

        // Deploy Proxy.
        deployed = _deployWithBeacon(salt, _initializer);
        assert(deployed == predicted);
    }

    function _deployStakedToken() internal returns (address) {
        bytes memory _initializer = abi.encodeWithSelector(IStakedToken.initialize.selector);
        return _deployProxyAndBeaconResolve(_initializer, uint256(Implementation.StToken));
    }

    function _deployRegistry(address registeredToken, address stToken) internal returns (address) {
        bytes memory _initializer =
            abi.encodeWithSelector(Registry.initialize.selector, registeredToken, stToken, initialGovernor);
        return _deployProxyAndBeaconResolve(_initializer, uint256(Implementation.Registry));
    }

    function _deployWithBeacon(bytes memory _initializer) internal returns (address) {
        return _deployWithBeacon(initialSalt, _initializer);
    }

    function _deployWithBeacon(bytes32 salt, bytes memory _initializer) internal returns (address proxy) {
        proxy = address(new BeaconProxy{ salt: salt }(address(this), _initializer));
    }

    // Register proxy with beacon.
    function _addBeaconResolver(address proxy, uint256 implementationIndex) internal {
        implementationIndexs[proxy] = implementationIndex;
    }

    function _setImplementation(uint256 implementationIndex, address newImplementation) internal {
        // Check auth.
        _checkRegistryOwner(msg.sender);

        // Validate input.
        if (newImplementation == address(0)) revert ISharedErrors.ZeroAddress();
        if (implementationIndex >= implementations.length) revert ISharedErrors.OutOfBounds();

        // Set and log.
        address oldImplementation = implementations[implementationIndex];
        implementations[implementationIndex] = newImplementation;

        emit LogImplementationSet(implementationIndex, oldImplementation, newImplementation);
    }

    function _checkAnyRole(address toCheck, uint256 role) internal view {
        if (address(registry) == address(0)) revert ISharedErrors.MissingDeployment();
        if (!registry.hasAnyRole(toCheck, role)) revert ISharedErrors.NotAuthorized();
    }

    function _checkRegistryOwner(address toCheck) internal view {
        // Owner check without registry.
        if (address(registry) == address(0)) {
            if (toCheck != initialGovernor) revert ISharedErrors.NotAuthorized();
        }

        // Owner check with registry.
        if (toCheck != registry.owner()) revert ISharedErrors.NotAuthorized();
    }
}
