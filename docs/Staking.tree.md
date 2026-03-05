# Staking.sol

### Events

#### eventLogRewardUpdate

#### eventLogSlash

#### eventLogClaimRewards

### Errors

#### errorZeroAddress

#### errorNotAuthorized

#### errorNotImplemented

#### errorInsufficientQueuedBalance

#### errorCheckPointNotYetReached

## Constructor

- When the contract is deployed with valid addresses for the token token, stToken token, and bounty manager, and valid
  strings for the name and symbol
  - It should correctly initialize the state variables with the provided values
- When the contract is deployed with the zero address for the TOKEN token
  - It should revert the transaction with a `ZeroAddress` error

## name function

- When the function is called
  - [] It should return the name of the Staking token

## symbol function

- When the function is called
  - [] It should return the symbol of the Staking token

## asset function

- When the function is called
  - [] It should return the address of the TOKEN token

### \_beforeWithdraw function

- When the withdraw function is called
  - [ ] It should tally the queued assets for the caller from the earliest valid index
  - When the tally is less than the assets
    - [ ] It should revert with an insufficientQueuedBalance error
  - When the tally is greater than or equal to the assets
    - When the lock period for the current checkpoint has not passed
      - [ ] It should revert with an errorCheckPointNotYetReached error
    - When the lock period for the current checkpoint has passed
      - [ ] It should reduce the value of the current checkpoint by the assets
      - [ ] It should update the earliest valid index to the current index

### totalAssets function

- When the function is called
  - It should return the difference between total deposits and total slashed

### mint function

- When the function is called with a certain amount and an address
  - It should revert with a NotImplemented error

## `totalQueuedByStaker` function

- [x] When the function is called with a certain address
  - [x] It should return the total queued amount for the specified Staker
  - [x] When a Staker has no queued amount
    - [x] It should return zero
  - [x] When a user queues an amount
    - [x] It should return the correct amount
    - [x] It should return the correct amount after the user withdraws
    - [x] It should return the correct amount after the user withdraws multiple times

## `EmergencyQueueWithdraw` function

- [] When the function is called with a certain amount of assets to withdraw and an owner address
  - **Success Case:**
    - [x] It ensures that the user's balance minus the queued amount is sufficient
    - [x] It calculates the shares equivalent to the assets to be withdrawn
    - [x] It adds a new checkpoint with the current block number and the assets to the redeem queue for the owner
    - [x] It increases the total queued amount by the assets
    - [x] It increases the queued amount for the specified Staker by the assets
    - [ ] It retrieves the reward amount and updates the reward debt of the owner
    - [x] It burns the stToken tokens from the owner equal to the assets
    - [x] It emits a `LogQueueWithdrawal` event with the owner, assets, and shares
    - [x] Returns the calculated shares
  - **Error Cases:**
    - [x] When the balance of the owner is less than the total queued plus assets
      - [x] It reverts with an `InsufficientBalance` error
  - **Owner Specifics:**
    - [ ] When the function is called by the owner
      - [ ] It directly proceeds to queuing and burning without spending allowance
  - **Non-Owner Specifics:**
    - [ ] When the function is called by someone other than the owner
      - [x] It calls `_spendAllowance` to handle the spending of the assets
  - **Return Value Check:**
    - [x] Verify that the correct shares equivalent to the withdrawn assets are returned

---

## Things mentioned in [spec](../docs/staking.md) but not in code

[batching](../docs/staking.md#batching) is this something we add external to the contract?

[stakingFactory](../docs/staking.md#staking-factory) is this something we add external to the contract?

todo: missing events in deposit, queueWithdraw, pullRewards.

- potentially missing logic in \_updateRewardAccounting where it should be checking time since last update and total
  staked before updating.
