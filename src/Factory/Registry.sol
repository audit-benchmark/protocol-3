// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { OwnableRoles } from "@solady/auth/OwnableRoles.sol";
import { SafeCastLib } from "@solady/utils/SafeCastLib.sol";
import { Initializable } from "@openzeppelin-upgradeable/proxy/utils/Initializable.sol";
import { IRegistry } from "../Interfaces/IRegistry.sol";

contract Registry is IRegistry, OwnableRoles, Initializable {
    /* -------------------------------- Constants ------------------------------- */

    uint256 public constant FACTORY_ROLE = 2; // 10 bitmap flag
    uint256 public constant DEPLOYER_ROLE = 4; // 100 bitmap flag
    uint256 public constant DAO_REPORT_RESOLUTION_ROLE = 8; // 1000 bitmap flag

    /* --------------------------------- Storage -------------------------------- */

    address public stToken;
    address public token;

    mapping(uint256 variableKey => Range range) public globalRanges;
    mapping(address treasury => Package package) public packages;
    mapping(address target => address treasury) public treasuryLookup;
    mapping(address userAddress => User userData) public userMap;
    address[] public users;
    address[] public treasuries;

    address public tokenRankDistributor;
    address public stakingDistributor;
    address public burnEscrow;
    address public reporter;

    /* ------------------------------- Constructor ------------------------------ */

    constructor() {
        _disableInitializers();
    }

    function initialize(address token_, address stToken_, address initialGovernor_) public initializer {
        // Set roles.
        _initializeOwner(initialGovernor_);
        _grantRoles(msg.sender, FACTORY_ROLE);
        _grantRoles(initialGovernor_, DEPLOYER_ROLE);

        // Set constants.
        token = token_;
        stToken = stToken_;

        // Set initial ranges.
        globalRanges[uint256(VariableKey.SLASH_AMOUNT)] = Range(100 ether, 100 ether);
        globalRanges[uint256(VariableKey.BOND_AMOUNT)] = Range(10 ether, 10 ether);
        globalRanges[uint256(VariableKey.APPEAL_COUNT)] = Range(1, 1);
        globalRanges[uint256(VariableKey.EXTENSION_COUNT)] = Range(2, 2);
        globalRanges[uint256(VariableKey.FIX_TIMEOUT_SECONDS)] = Range(5 days, 5 days);
        globalRanges[uint256(VariableKey.APPEAL_TIMEOUT_SECONDS)] = Range(1 weeks, 1 weeks);
        globalRanges[uint256(VariableKey.WITHDRAWAL_DELAY_SECONDS)] = Range(28 days, 28 days);
    }

    /* --------------------------------- Getters -------------------------------- */

    function bountyManager() external view returns (address) {
        return packages[treasuryLookup[msg.sender]].bounty;
    }

    function getRange(VariableKey key) external view returns (Range memory) {
        return globalRanges[uint256(key)];
    }

    /* -------------------------- Governance Functions -------------------------- */

    function setRange(VariableKey key, Range calldata range) external {
        _checkOwner();
        _setRange(uint256(key), range);
    }

    function setRange(uint256 key, Range calldata range) external {
        _checkOwner();
        _setRange(key, range);
    }

    function setTokenRankDistributor(address distributor) external {
        _checkOwner();
        if (distributor == address(0)) revert ZeroAddress();

        tokenRankDistributor = distributor;

        emit LogTokenRankDistributorSet(distributor);
    }

    function setStakingDistributor(address distributor) external {
        _checkOwner();
        if (distributor == address(0)) revert ZeroAddress();

        stakingDistributor = distributor;

        emit LogStakingDistributorSet(distributor);
    }

    function setBurnEscrow(address newAddress) external {
        _checkOwner();
        if (newAddress == address(0)) revert ZeroAddress();

        burnEscrow = newAddress;

        emit LogBurnEscrowSet(newAddress);
    }

    /* ---------------------------- Factory Functions --------------------------- */

    function setReporter(address newAddress) external {
        _checkRoles(FACTORY_ROLE);
        if (newAddress == address(0)) revert ZeroAddress();

        reporter = newAddress;

        emit LogReporterSet(newAddress);
    }

    function addUser(address user) external {
        _checkRoles(FACTORY_ROLE);
        if (user == address(0)) revert ZeroAddress();
        if (userMap[user].registered) revert AlreadyRegistered();

        userMap[user].registered = true;
        userMap[user].idx = SafeCastLib.toUint128(users.length);

        users.push(user);

        emit LogUserAdded(user);
    }

    function addTreasury(address treasury) external {
        _checkRoles(FACTORY_ROLE);
        if (treasury == address(0)) revert ZeroAddress();
        if (packages[treasury].registered) revert AlreadyRegistered();

        treasuries.push(treasury);
        packages[treasury].registered = true;

        emit LogTreasuryAdded(treasury);
    }

    function addBounty(address treasury, address bounty) external {
        _checkRoles(FACTORY_ROLE);
        if (bounty == address(0)) revert ZeroAddress();
        if (!packages[treasury].registered) revert NotRegistered();

        // Set bounty lookup.
        packages[treasury].bounty = bounty;

        // Set reverse lookup.
        treasuryLookup[bounty] = treasury;

        emit LogBountyAdded(address(treasury), bounty);
    }

    function addStaking(address treasury, address staking) external {
        _checkRoles(FACTORY_ROLE);
        if (staking == address(0)) revert ZeroAddress();
        if (!packages[treasury].registered) revert NotRegistered();

        // Set staking lookup.
        packages[treasury].staking = staking;

        // Set reverse lookup.
        treasuryLookup[staking] = treasury;

        emit LogStakingAdded(address(treasury), staking);
    }

    /* -------------------------------- Internal -------------------------------- */

    function _setRange(uint256 key, Range calldata range) internal {
        globalRanges[key] = range;

        emit LogRangeSet(key, range);
    }
}
