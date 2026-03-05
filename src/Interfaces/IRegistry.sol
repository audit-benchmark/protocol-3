// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { ISharedErrors } from "./ISharedErrors.sol";

interface IRegistry is ISharedErrors {
    /* ---------------------------------- Types --------------------------------- */

    struct Range {
        uint128 min;
        uint128 max;
    }

    struct Package {
        bool registered;
        address staking;
        address bounty;
    }

    struct User {
        bool registered;
        uint128 idx;
    }

    enum VariableKey {
        SLASH_AMOUNT,
        BOND_AMOUNT,
        APPEAL_COUNT,
        EXTENSION_COUNT,
        FIX_TIMEOUT_SECONDS,
        APPEAL_TIMEOUT_SECONDS,
        WITHDRAWAL_DELAY_SECONDS
    }

    /* --------------------------------- Events --------------------------------- */

    event LogRangeSet(uint256 indexed key, Range range);
    event LogTokenRankDistributorSet(address indexed distributor);
    event LogStakingDistributorSet(address indexed distributor);
    event LogBurnEscrowSet(address indexed newAddress);
    event LogReporterSet(address indexed newAddress);
    event LogTreasuryAdded(address indexed treasury);
    event LogUserAdded(address indexed user);
    event LogBountyAdded(address indexed treasury, address indexed bounty);
    event LogStakingAdded(address indexed treasury, address indexed staking);

    /* ----------------------------- Initialization ----------------------------- */

    function initialize(address token_, address stToken_, address initialGovernor_) external;

    /* --------------------------------- Getters -------------------------------- */

    function bountyManager() external view returns (address);
    function getRange(VariableKey key) external view returns (Range memory);

    /* -------------------------- Governance Functions -------------------------- */

    function setRange(VariableKey key, Range calldata range) external;
    function setRange(uint256 key, Range calldata range) external;
    function setTokenRankDistributor(address distributor) external;
    function setStakingDistributor(address distributor) external;

    /* ---------------------------- Factory Functions --------------------------- */
    function addTreasury(address treasury) external;
    function addBounty(address treasury, address bounty) external;
    function addStaking(address treasury, address staking) external;
}
