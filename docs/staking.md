# Token Steeping

Steeping refers to the act of locking some of your `$TOKEN` against a specific project now, in return for some portion of
their chai rewards organic later. The project receives funding today, while the Staker receives continuous chai rewards
for some period of time into the future.

In short, Stakers earn rewards while staking.

## Participants

### Staker

- Stakes specified amount of `$TOKEN` into the staking contract to begin staking
- Withdraws specified amount of `$TOKEN` to end staking
- Claims `$TOKEN` rewards once earned

### Distributor

- Distributes rewards to the `staking` contract

### Package Owner

- Deploys the `staking` contract

### Bounty Manager

A contract based participant interfacing between the staking program and the bounty program.

The Bounty Manager:

- MAY remove `$TOKEN` from staking
- `$TOKEN` withdrawn from staking MUST be from staked `$TOKEN` and NOT from rewards

## Deposit

On staking:

- `$TOKEN` tokens are locked into a vault
- the `staker's` total deposit amount is increased
- the contract's total deposit amount is increased
- `stTOKEN` tokens are minted to the `staker` at a 1:1 ratio
- the `staker's` share of incoming rewards is increased pro rata
- event MUST be logged
- MUST update accounting

## Withdrawal `queueWithdraw`

On withdrawal:

- MUST update accounting
- the `staker` burns `stTOKEN` at a 1:1 ratio
- the `stakers's` total deposit amount is reduced
- the contract's total deposit amount is reduced
- the `staker's` share of incoming rewards is decreased pro rata
- the `$TOKEN` withdrawn is locked for `28 days`. these locked `$TOKEN` do not receive rewards
- event MUST be logged

## Complete Withdrawal `withdraw` or `redeem`

After the locked period ends, `staker` MAY call complete withdrawal:

- All locked tokens transferred to `staker`

## Claim

On claiming rewards:

- MUST update accounting
- the `staker` MAY redeposit rewards OR the `staker` MAY receive the rewards directly
- `staker's` claimed reward amount is increased
- `$TOKEN` rewards are transferred to `staker`
- event MUST be logged

## Claim and Re-stake

- `staker` may claim rewards and deposit all in a single tx

## Pull Rewards

On pulling rewards:

- MUST update accounting
- the merkle distributor is called with associated merkle proof and cumulative reward amount
- `$TOKEN` rewards are transferred into the `Staking` contract
- event MUST be logged

## Update Accounting

- MUST NOT update if no time has passed since last update
- MUST NOT update if no `$TOKEN` staked
- total rewards per share (accumulator) is increased
- last update is set to current timestamp

## Bounty Claim (slash)

- MUST update accounting
- MUST ONLY be called by `bounty manager`
- MUST increase cumulative bounty claimed
- `$TOKEN` queued for withdrawal is still available for bounties
- staking amounts and amounts queued for withdrawal are reduced based on bounty claims

## Emergency Withdraw

- MUST NOT update accounting
- the `$TOKEN` withdrawn is locked for `28 days`. these locked `$TOKEN` do not receive rewards
- each separate withdraw event goes into a queue

# Steeping Factory

## Deploy

- deploy's new `staking` contract
- `staking` address MUST be generated with a salt and the package treasury address combined
- event MUST be logged

## Batching

- batch operations MAY be performed through the factory
  - batch deposit: deposit into multiple staking contracts
  - batch withdraw: withdraw from multiple staking contracts
  - batch claim: claim from multiple staking contracts
  - batch update: update accounting for multiple staking contracts
  - batch pull rewards: pull rewards into multiple staking contracts
