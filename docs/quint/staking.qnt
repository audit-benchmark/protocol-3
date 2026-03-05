// WARNING INCOMPLETE AND INCORRECT
// USED A SCRATCHPAD ONLY
module staking {

    // Helpers
    type Addr = str
    type UInt = int

    pure val MAX_UINT = 2^256 - 1
    pure def isUInt(i: int): bool = (0 <= i and i <= MAX_UINT)
    pure def mulDiv(a: int, b: int, c: int): int = (a * b) / c
    pure def mulMod(a: int, b: int, c: int): int = (a * b) % c
    pure def mulDivUp(a: int, b: int, c: int): int = if (mulMod(a, b, c) == 0) mulDiv(a, b, c) else mulDiv(a, b, c) + 1

    def require(cond: bool): bool = cond

    pure val ADDR: Set[Addr] = Set("alice", "bob", "carol")

    // Rewards
    val ACCUMULATOR_PRECISION = 1000000000000 // 1e12
    var totalRewardsClaimed: int
    var totalRewardsPulled: int
    var accRewardsPerShare: int
    
    // Slashing
    var totalSlashed: int

    // Depositor Accounting
    var totalAssets: int
    var totalDeposits: int

    // Share Accounting
    val totalSupply = ADDR.fold(0, (sum, a) => sum + balanceOf.get(a))
    var rewardDebt: Addr -> int
    var balanceOf: Addr -> int
    var redeemQueue: Addr -> int
    var tokenBalance: Addr -> int

    val state = {
        balanceOf: balanceOf,
        rewardDebt: rewardDebt,
        redeemQueue: redeemQueue,
        tokenBalance: tokenBalance,
    }

    // ERC4626
    def convertToShares(_assets: int): int = mulDiv(_assets, totalSupply + 1, totalAssets + 1)
    def previewWithdraw(_assets: int): int = mulDivUp(_assets, totalSupply + 1, totalAssets + 1)

    // Reward Accounting
    def rewardAmount(shares: UInt): int = if (totalRewardsPulled == 0) 0 else if (totalSupply == 0) 0 else (shares * accRewardsPerShare) / ACCUMULATOR_PRECISION

    def netRewardAmount(sender: Addr): int = rewardAmount(balanceOf.get(sender) - redeemQueue.get(sender)) - rewardDebt.get(sender)

    action init: bool = all {

        // Rewards
        totalRewardsClaimed' = 0,
        totalRewardsPulled' = 0,
        accRewardsPerShare' = 0,

        // Slashing
        totalSlashed' = 0,

        // Depositor Accounting
        totalAssets' = 0,
        totalDeposits' = 0,

        // Share Accounting
        balanceOf' = ADDR.mapBy(a => 0),
        rewardDebt' = ADDR.mapBy(a => 0),
        redeemQueue' = ADDR.mapBy(a => 0),
        tokenBalance' = ADDR.mapBy(a => 10000 * 10^18),
    }

    action step: bool = {
        nondet sender = oneOf(ADDR)
        nondet amount = oneOf(0.to(1000 * 10^18))
        any {
            deposit(sender, amount),
            pullRewards(amount),
            queueWithdrawal(sender, amount),
            withdraw(sender, amount),
            claimRewards(sender),
        }
    }

    action deposit(staker: Addr, amount: int): bool = all {
        // Pre-conditions
        require(isUInt(amount)),

        // Reward Debt
        rewardDebt' = rewardDebt.set(staker, rewardDebt.get(staker) + rewardAmount(convertToShares(amount))),

        // Staking
        totalDeposits' = totalDeposits + amount,
        totalAssets' = totalAssets + amount,
        tokenBalance' = tokenBalance.set(staker, tokenBalance.get(staker) - amount),

        // ERC4626
        balanceOf' = balanceOf.set(staker, balanceOf.get(staker) + convertToShares(amount)),

        // Post-conditions
        tokenBalance.get(staker) >= 0,


        /* -------------------------------- Unchanged ------------------------------- */

        // Rewards
        totalRewardsClaimed' = totalRewardsClaimed,
        totalRewardsPulled' = totalRewardsPulled,
        accRewardsPerShare' = accRewardsPerShare,

        // Slashing
        totalSlashed' = totalSlashed,

        // Share Accounting
        redeemQueue' = redeemQueue,
    }

    action pullRewards(rewardDelta: UInt): bool = all {
        require(isUInt(rewardDelta)),
        require(totalSupply > 0),

        // State updates
        accRewardsPerShare' = accRewardsPerShare + ((rewardDelta * ACCUMULATOR_PRECISION) / totalSupply),
        totalRewardsPulled' = totalRewardsPulled + rewardDelta,

        /* -------------------------------- Unchanged ------------------------------- */

        // Rewards
        totalRewardsClaimed' = totalRewardsClaimed,

        // Slashing
        totalSlashed' = totalSlashed,

        // Depositor Accounting
        totalAssets' = totalAssets,
        totalDeposits' = totalDeposits,

        // Share Accounting
        balanceOf' = balanceOf,
        rewardDebt' = rewardDebt,
        redeemQueue' = redeemQueue,
        tokenBalance' = tokenBalance,
    }

    action claimRewards(staker: Addr): bool = all {

        // Pre-conditions
        require(netRewardAmount(staker) > 0),

        // State updates
        tokenBalance' = tokenBalance.set(
            staker,
            tokenBalance.get(staker) + netRewardAmount(staker)
        ),
        totalRewardsClaimed' = totalRewardsClaimed + netRewardAmount(staker),
        // TODO wrong: below should be reward amount for balance - redeem queue
        rewardDebt' = rewardDebt.set(staker, netRewardAmount(staker)),

        /* -------------------------------- Unchanged ------------------------------- */

        // Rewards
        totalRewardsPulled' = totalRewardsPulled,
        accRewardsPerShare' = accRewardsPerShare,

        // Slashing
        totalSlashed' = totalSlashed,

        // Depositor Accounting
        totalAssets' = totalAssets,
        totalDeposits' = totalDeposits,

        // Share Accounting
        balanceOf' = balanceOf,
        redeemQueue' = redeemQueue,
    }

    action queueWithdrawal(staker: Addr, amount: UInt): bool = all {
        // Pre-conditions
        require(isUInt(amount)),
        require(previewWithdraw(amount) <= balanceOf.get(staker) - redeemQueue.get(staker)),
        
        // State updates
        redeemQueue' = redeemQueue.set(staker, redeemQueue.get(staker) + amount),
        rewardDebt' = rewardDebt.set(staker, rewardDebt.get(staker) - rewardAmount(previewWithdraw(amount))),


        /* -------------------------------- Unchanged ------------------------------- */

        // Rewards
        totalRewardsClaimed' = totalRewardsClaimed,
        totalRewardsPulled' = totalRewardsPulled,
        accRewardsPerShare' = accRewardsPerShare,

        // Slashing
        totalSlashed' = totalSlashed,

        // Depositor Accounting
        totalAssets' = totalAssets,
        totalDeposits' = totalDeposits,

        // Share Accounting
        balanceOf' = balanceOf,
        tokenBalance' = tokenBalance,
    }

    action withdraw(staker: Addr, amount: UInt): bool = all {
        // Pre-conditions
        require(isUInt(amount)),
        require(amount <= redeemQueue.get(staker)),

        // State updates
        redeemQueue' = redeemQueue.set(staker, redeemQueue.get(staker) - amount),
        tokenBalance' = tokenBalance.set(staker, tokenBalance.get(staker) + previewWithdraw(amount)),
        balanceOf' = balanceOf.set(staker, balanceOf.get(staker) - previewWithdraw(amount)),
        totalAssets' = totalAssets - amount,

        /* -------------------------------- Unchanged ------------------------------- */

        // Rewards
        totalRewardsClaimed' = totalRewardsClaimed,
        totalRewardsPulled' = totalRewardsPulled,
        accRewardsPerShare' = accRewardsPerShare,

        // Slashing
        totalSlashed' = totalSlashed,

        // Depositor Accounting
        totalDeposits' = totalDeposits,

        // Share Accounting
        rewardDebt' = rewardDebt,
    }


    val totalSuppyDoesNotOverflowInv: bool = isUInt(totalSupply)
    val totalAssetsDoesNotOverflowInv: bool = isUInt(totalAssets)
    val totalDepositsDoesNotOverflowInv: bool = isUInt(totalDeposits)
    val totalRewardsClaimedDoesNotOverflowInv: bool = isUInt(totalRewardsClaimed)
    val totalRewardsPulledDoesNotOverflowInv: bool = isUInt(totalRewardsPulled)
    val totalSlashedDoesNotOverflowInv: bool = isUInt(totalSlashed)
    val accRewardsPerShareDoesNotOverflowInv: bool = isUInt(accRewardsPerShare)
    val rewardDebtDoesNotOverflowInv: bool = ADDR.forall(a => isUInt(rewardDebt.get(a)))
    val balanceOfDoesNotOverflowInv: bool = ADDR.forall(a => isUInt(balanceOf.get(a)))
    val redeemQueueDoesNotOverflowInv: bool = ADDR.forall(a => isUInt(redeemQueue.get(a)))
    val tokenBalanceDoesNotOverflowInv: bool = ADDR.forall(a => isUInt(tokenBalance.get(a)))

    temporal NoBalanceOfOverflow: bool = always(balanceOfDoesNotOverflowInv)
    temporal NoRewardDebtOverflow: bool = always(rewardDebtDoesNotOverflowInv)
    temporal NoRedeemQueueOverflow: bool = always(redeemQueueDoesNotOverflowInv)
    temporal NoAccRewardsPerShareOverflow: bool = always(accRewardsPerShareDoesNotOverflowInv)
    temporal NoTotalSlashedOverflow: bool = always(totalSlashedDoesNotOverflowInv)
    temporal NoTotalRewardsPulledOverflow: bool = always(totalRewardsPulledDoesNotOverflowInv)
    temporal NoTotalRewardsClaimedOverflow: bool = always(totalRewardsClaimedDoesNotOverflowInv)
    temporal NoTotalDepositsOverflow: bool = always(totalDepositsDoesNotOverflowInv)
    temporal NoTotalAssetsOverflow: bool = always(totalAssetsDoesNotOverflowInv)
    temporal NoTotalSupplyOverflow: bool = always(totalSuppyDoesNotOverflowInv)
    temporal NoTokenBalanceOverflow: bool = always(tokenBalanceDoesNotOverflowInv)

}