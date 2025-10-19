# Bitcoin Savings Protocol

A robust Clarity smart contract for creating goal-oriented savings accounts on the Stacks blockchain with automatic rewards and flexible lock periods.

## Overview

The Bitcoin Savings Protocol enables users to create savings accounts with:
- Customizable savings goals
- Time-locked deposits for disciplined saving
- Automatic reward accumulation (5% annual rate)
- Milestone tracking (25%, 50%, 75%, 100%)
- Emergency withdrawal options with penalties

## Key Features

### 🎯 Core Functionality
- **Create Account**: Set your savings goal and lock period
- **Deposit Funds**: Add STX to your savings with minimum 1 STX per deposit
- **Earn Rewards**: Automatic 5% annual reward calculation
- **Withdraw**: Access funds after lock period expires
- **Emergency Withdraw**: Early access with 10% penalty

### 📊 Tracking & Analytics
- Real-time balance and reward calculations
- Goal progress milestones (25%, 50%, 75%, 100%)
- Complete withdrawal history
- Total protocol statistics (savings, accounts)

### 🔒 Security Features
- Time-locked withdrawals prevent impulsive spending
- Maximum lock period: ~10 years (52,560,000 blocks)
- Emergency pause mechanism for admin
- Prevention of double withdrawals
- Comprehensive error handling (10 error codes)

## Public Functions

### User Functions

#### `create-account`
```clarity
(create-account (goal-amount uint) (lock-blocks uint))
```
Create a new savings account with target goal and lock duration.
- **goal-amount**: Target savings amount (minimum 1,000,000 microSTX)
- **lock-blocks**: Number of blocks to lock funds
- **Returns**: `(ok true)` on success

#### `deposit`
```clarity
(deposit (amount uint))
```
Deposit STX into your savings account. Automatically calculates and adds accumulated rewards.
- **amount**: Amount to deposit (minimum 1 STX)
- **Returns**: `(ok new-balance)` - your updated balance

#### `withdraw`
```clarity
(withdraw)
```
Withdraw all funds including rewards after lock period expires.
- Applies 2% protocol fee
- Only available after lock period
- **Returns**: `(ok net-amount)` - amount transferred to you

#### `emergency-withdraw`
```clarity
(emergency-withdraw)
```
Withdraw funds before lock period expires with 10% penalty.
- Use only in emergencies
- No protocol fee applied
- **Returns**: `(ok withdraw-amount)` after penalty

#### `extend-lock`
```clarity
(extend-lock (additional-blocks uint))
```
Extend your lock period to earn more rewards.
- **additional-blocks**: Blocks to add to current lock period
- **Returns**: `(ok new-lock-until)` - new unlock block height

### Admin Functions

#### `set-protocol-fee`
```clarity
(set-protocol-fee (new-fee uint))
```
Adjust protocol fee (owner only, max 10%).

#### `toggle-pause`
```clarity
(toggle-pause)
```
Enable/disable emergency pause (owner only).

#### `collect-fees`
```clarity
(collect-fees (amount uint))
```
Withdraw accumulated protocol fees (owner only).

## Read-Only Functions

### `get-account`
```clarity
(get-account (account principal))
```
Returns complete account details including balance, goal, lock period, and rewards.

### `calculate-reward`
```clarity
(calculate-reward (account principal))
```
Calculate pending rewards for an account based on time elapsed and balance.

### `is-goal-reached`
```clarity
(is-goal-reached (account principal))
```
Check if account has reached savings goal.

### `can-withdraw`
```clarity
(can-withdraw (account principal))
```
Check if account is eligible for withdrawal (lock expired, not withdrawn).

### `get-milestones`
```clarity
(get-milestones (account principal))
```
Returns milestone achievement status (25%, 50%, 75%, 100%).

### `get-total-savings` / `get-total-accounts`
View protocol-wide statistics.

## Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `min-deposit` | 1,000,000 | Minimum deposit (1 STX) |
| `max-lock-period` | 52,560,000 | Maximum lock (~10 years) |
| `reward-rate` | 5 | Annual reward percentage |
| `protocol-fee` | 2 | Withdrawal fee percentage |

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Admin function called by non-owner |
| u101 | `err-insufficient-balance` | Balance too low for operation |
| u102 | `err-invalid-amount` | Amount below minimum or invalid |
| u103 | `err-account-exists` | Account already created |
| u104 | `err-account-not-found` | No account for this principal |
| u105 | `err-withdrawal-locked` | Lock period not expired |
| u106 | `err-goal-not-met` | Savings goal not reached |
| u107 | `err-invalid-lock-period` | Lock period exceeds maximum |
| u108 | `err-transfer-failed` | STX transfer failed |
| u109 | `err-already-withdrawn` | Funds already withdrawn |

## Usage Example

```clarity
;; 1. Create account with 100 STX goal, 1 year lock (~52,560 blocks)
(contract-call? .btc-savings create-account u100000000 u52560)

;; 2. Deposit 10 STX
(contract-call? .btc-savings deposit u10000000)

;; 3. Check progress
(contract-call? .btc-savings get-account tx-sender)
(contract-call? .btc-savings get-milestones tx-sender)

;; 4. Calculate current rewards
(contract-call? .btc-savings calculate-reward tx-sender)

;; 5. After lock expires, withdraw
(contract-call? .btc-savings withdraw)
```

## Reward Calculation

Rewards are calculated using the formula:
```
reward = (balance × reward-rate × blocks-passed) / (annual-blocks × 100)
```

Where:
- `reward-rate` = 5% (annual)
- `annual-blocks` = 52,560 (approximate blocks per year)
- Rewards compound on each deposit

## Fee Structure

- **Regular Withdrawal**: 2% protocol fee (adjustable by admin, max 10%)
- **Emergency Withdrawal**: 10% penalty (no protocol fee)
- **Deposits**: No fees

## Security Considerations

1. **Lock Period**: Prevents impulsive withdrawals
2. **One-time Withdrawal**: Cannot withdraw twice from same account
3. **Emergency Pause**: Admin can halt operations if needed
4. **Maximum Limits**: Prevents excessive lock periods
5. **Validation**: All inputs validated before execution

