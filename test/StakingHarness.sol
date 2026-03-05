// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.20;

import { Staking } from "../src/Staking/Staking.sol";

contract StakingHarness is Staking {
    function exposed_rewardDebt(address account) external view returns (uint256) {
        return uint256(_rewardDebt[account]);
    }

    function exposed_accRewardsPerShare() external view returns (uint256) {
        return _accRewardsPerShare;
    }

    function exposed_totalRewardsPulled() external view returns (uint256) {
        return _totalRewardsPulled;
    }

    function exposed_updateRewardAccounting(uint256 rewardDelta) external returns (uint256 updatedCumulativeRewards) {
        return _updateRewardAccounting(rewardDelta);
    }
}
