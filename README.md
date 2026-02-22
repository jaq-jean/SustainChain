# SustainChain

A sustainability initiative protocol built on the Stacks blockchain that enables communities to register eco-practices, benchmark adoption, vote on initiatives, and earn SUST reward tokens for sustainable behavior.

---

## Table of Contents

- [Description](#description)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions Documentation](#contract-functions-documentation)
  - [Public Functions](#public-functions)
  - [Read-Only Functions](#read-only-functions)
- [Error Codes](#error-codes)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)

---

## Description

SustainChain is a decentralized sustainability protocol deployed on the Stacks blockchain using the Clarity smart contract language. It provides a trustless mechanism for communities to:

- Propose and vote on eco-practices worth incentivizing
- Record their adoption of approved sustainable behaviors
- Earn SustainToken (SUST) rewards for consistent participation
- Track community-wide progress through on-chain benchmarks

The protocol is designed to make sustainable behavior economically rewarding. Participants register once, then report their adoption of active eco-practices to mint SUST tokens directly to their wallet. A configurable benchmark system rewards participants who reach sustained engagement milestones with a bonus token multiplier.

---

## Features

**Community-Governed Practice Activation**
Eco-practices begin in a pending state and require a minimum of three community approval votes before they become active. This prevents unilateral control over which behaviors are incentivized.

**Eco-Practice Reporting with Cooldown Enforcement**
Participants can report adoption of any active eco-practice. A 144-block cooldown (approximately one day on the Stacks network) is enforced per participant per practice, preventing reward farming while allowing consistent daily engagement.

**Tiered SUST Token Rewards**
Every valid report mints a configurable base reward of SUST tokens directly to the participant. When a participant reaches the community benchmark for a practice for the first time, they receive an additional 2x bonus reward on top of the standard payout.

**SIP-010 Fungible Token Standard**
The SUST token fully implements the SIP-010 fungible token standard, making it compatible with Stacks wallets, decentralized exchanges, and other SIP-010-aware contracts without additional integration work.

**Community Benchmarking and Statistics**
The protocol tracks per-practice adoption metrics including total reports, unique participants, and average reports per participant. These on-chain statistics provide transparent community benchmarks that any application can query.

**Admin Lifecycle Management**
The contract owner can add new practices, update benchmark targets and reward amounts, deactivate practices that are no longer relevant, reactivate previously deactivated practices, and pause or resume the entire protocol in emergency situations.

**Global Protocol Statistics**
A single read-only call returns protocol-wide totals covering registered practices, participants, and cumulative tokens distributed, making it straightforward to build dashboards and analytics on top of the contract.

---

## Technical Specifications

| Property               | Value                                    |
|------------------------|------------------------------------------|
| Blockchain             | Stacks                                   |
| Smart Contract Language| Clarity 3                                |
| Token Standard         | SIP-010 Fungible Token                   |
| Token Name             | SustainToken                             |
| Token Symbol           | SUST                                     |
| Token Decimals         | 6                                        |
| Token URI              | https://sustainchain.io/token            |
| Epoch                  | Latest                                   |
| Contract File          | SustainChain_contract/contracts/SustainChain.clar |
| Test Framework         | Vitest with Clarinet JS SDK              |

### Protocol Constants

| Constant                   | Value          | Description                                             |
|----------------------------|----------------|---------------------------------------------------------|
| MIN-VOTES-TO-ACTIVATE      | 3              | Approval votes required to activate a pending practice  |
| REPORT-COOLDOWN-BLOCKS     | 144 blocks     | Minimum blocks between reports per participant per practice (~1 day) |
| MAX-REWARD-PER-PRACTICE    | 1,000,000,000 micro-SUST | Maximum base reward per practice (1,000 SUST) |
| BENCHMARK-BONUS-MULTIPLIER | 2x             | Reward multiplier applied when a benchmark is first achieved |

### Practice Status Codes

| Code | Status   | Description                                              |
|------|----------|----------------------------------------------------------|
| 0    | PENDING  | Awaiting community votes to reach activation threshold   |
| 1    | ACTIVE   | Accepting reports and distributing rewards               |
| 2    | INACTIVE | Halted; no new reports accepted                          |

### Token Denomination

SUST uses 6 decimal places. All amounts in the contract are expressed in micro-SUST. To convert to whole SUST tokens, divide by 1,000,000.

| Micro-SUST Value | SUST Value |
|------------------|------------|
| 1,000,000        | 1 SUST     |
| 1,000,000,000    | 1,000 SUST |

### Project Structure

```
SustainChain/
├── README.md
├── .gitignore
└── SustainChain_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── tsconfig.json
    ├── vitest.config.js
    ├── contracts/
    │   └── SustainChain.clar
    ├── settings/
    │   ├── Devnet.toml
    │   ├── Testnet.toml
    │   └── Mainnet.toml
    └── tests/
        └── SustainChain.test.ts
```

---

## Installation

### Prerequisites

- [Node.js](https://nodejs.org/) v18 or later
- [Clarinet](https://github.com/hirosystems/clarinet) v2 or later
- npm or yarn

### Install Clarinet

Follow the official Hiro documentation to install Clarinet for your operating system:

```bash
# macOS via Homebrew
brew install hirosystems/tap/clarinet

# Verify installation
clarinet --version
```

### Clone the Repository

```bash
git clone <repository-url>
cd SustainChain/SustainChain_contract
```

### Install Node Dependencies

```bash
npm install
```

This installs the Clarinet JS SDK, Vitest, and Stacks transaction libraries required for running the test suite.

### Verify the Contract

Run the Clarinet static checker to confirm the contract compiles without errors:

```bash
clarinet check
```

---

## Usage Examples

The examples below use the Clarinet console for interactive testing. Start it with:

```bash
clarinet console
```

### 1. Register as a Participant

Before reporting practices or voting, each user must register once.

```clarity
;; Called by the participant's own wallet
(contract-call? .SustainChain register-participant)
;; Returns: (ok true)
```

### 2. Add an Eco-Practice (Admin Only)

The contract owner adds practices. Newly added practices start in PENDING status.

```clarity
(contract-call? .SustainChain add-eco-practice
    "Compost Weekly"
    "Compost household organic waste at least once per week."
    u10          ;; benchmark-target: 10 reports to achieve benchmark
    u500000)     ;; base-reward: 0.5 SUST per report (in micro-SUST)
;; Returns: (ok u1)  -- the new practice ID
```

### 3. Vote on a Pending Practice

Registered participants vote to approve or reject a practice. Three approval votes activate it.

```clarity
;; Vote to approve practice ID 1
(contract-call? .SustainChain vote-on-practice u1 true)
;; Returns: (ok true)

;; Vote to reject practice ID 1
(contract-call? .SustainChain vote-on-practice u1 false)
;; Returns: (ok true)
```

### 4. Report Adoption of an Eco-Practice

Once a practice is active, registered participants can report their adoption to earn SUST tokens. The cooldown period must have elapsed since the participant's last report for the same practice.

```clarity
(contract-call? .SustainChain report-eco-practice u1)
;; Returns: (ok { reward: u500000, bonus: u0, total-reports: u1 })

;; On the report that first hits the benchmark target, bonus tokens are included:
;; Returns: (ok { reward: u500000, bonus: u1000000, total-reports: u10 })
```

### 5. Transfer SUST Tokens

Transfer SUST tokens to another principal. The caller must be the sender.

```clarity
(contract-call? .SustainChain transfer
    u2000000                                          ;; amount: 2 SUST
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRCBLAJH   ;; sender (must be tx-sender)
    'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG   ;; recipient
    none)                                             ;; memo (optional)
;; Returns: (ok true)
```

### 6. Query Protocol Statistics

```clarity
;; Full protocol summary
(contract-call? .SustainChain get-protocol-stats)
;; Returns:
;; {
;;   total-practices: u3,
;;   total-participants: u47,
;;   total-tokens-distributed: u85000000,
;;   contract-active: true
;; }

;; Community benchmark for practice 1
(contract-call? .SustainChain get-community-benchmark u1)
;; Returns: (some {
;;   practice-name: "Compost Weekly",
;;   benchmark-target: u10,
;;   total-reports: u234,
;;   unique-participants: u31,
;;   status: u1,
;;   avg-reports-per-participant: u7
;; })

;; Check a participant's SUST balance
(contract-call? .SustainChain get-balance
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRCBLAJH)
;; Returns: (ok u5500000)

;; Check if a participant has achieved the benchmark for practice 1
(contract-call? .SustainChain has-achieved-benchmark
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRCBLAJH
    u1)
;; Returns: true
```

### Running the Test Suite

```bash
# Run tests once
npm test

# Run tests with coverage and cost analysis
npm run test:report

# Watch mode: re-run on file changes
npm run test:watch
```

---

## Contract Functions Documentation

### Public Functions

Public functions modify contract state and require a signed transaction. They return a `response` type: `(ok ...)` on success or `(err uint)` on failure.

---

#### `register-participant`

Registers the transaction sender as a SustainChain participant. Must be called once before a principal can vote on practices or report eco-practice adoption.

**Parameters:** None

**Returns:** `(response bool uint)`

**Errors:**
- `ERR-CONTRACT-PAUSED (u107)` - The contract is currently paused
- `ERR-ALREADY-REGISTERED (u101)` - The caller is already registered

**Access:** Any principal

---

#### `add-eco-practice`

Adds a new eco-practice to the protocol. The practice starts in PENDING status and requires community votes to become active.

**Parameters:**

| Parameter          | Type               | Description                                              |
|--------------------|--------------------|----------------------------------------------------------|
| `name`             | `(string-ascii 64)`| Short display name for the practice                      |
| `description`      | `(string-ascii 256)`| Human-readable description of the practice              |
| `benchmark-target` | `uint`             | Number of reports a participant must submit to achieve the community benchmark |
| `base-reward`      | `uint`             | Micro-SUST tokens minted per valid report (max: 1,000,000,000) |

**Returns:** `(response uint uint)` - Returns the assigned practice ID on success

**Errors:**
- `ERR-NOT-AUTHORIZED (u100)` - Caller is not the contract owner
- `ERR-CONTRACT-PAUSED (u107)` - The contract is currently paused
- `ERR-INVALID-PARAMS (u108)` - Name is empty, benchmark-target is zero, base-reward is zero, or base-reward exceeds maximum

**Access:** Contract owner only

---

#### `vote-on-practice`

Casts a vote to approve or reject a PENDING eco-practice. Each registered participant may vote once per practice. When the cumulative approval votes reach the `MIN-VOTES-TO-ACTIVATE` threshold (3), the practice is automatically set to ACTIVE.

**Parameters:**

| Parameter     | Type   | Description                           |
|---------------|--------|---------------------------------------|
| `practice-id` | `uint` | ID of the practice to vote on         |
| `approve`     | `bool` | `true` to approve, `false` to reject  |

**Returns:** `(response bool uint)`

**Errors:**
- `ERR-CONTRACT-PAUSED (u107)` - The contract is currently paused
- `ERR-NOT-REGISTERED (u102)` - Caller is not a registered participant
- `ERR-PRACTICE-NOT-FOUND (u103)` - No practice exists with the given ID
- `ERR-PRACTICE-INACTIVE (u104)` - Practice is not in PENDING status
- `ERR-ALREADY-VOTED (u105)` - Caller has already voted on this practice

**Access:** Registered participants

---

#### `report-eco-practice`

Records the caller's adoption of an active eco-practice. Mints SUST tokens to the caller: the base reward for the report, plus a 2x benchmark bonus if this report is the one that first brings the caller's total for this practice to or above the `benchmark-target`.

A 144-block cooldown is enforced between successive reports from the same participant for the same practice.

**Parameters:**

| Parameter     | Type   | Description                                       |
|---------------|--------|---------------------------------------------------|
| `practice-id` | `uint` | ID of the active eco-practice being reported      |

**Returns:** `(response { reward: uint, bonus: uint, total-reports: uint } uint)`

- `reward` - Base micro-SUST minted for this report
- `bonus` - Additional micro-SUST minted if the benchmark was achieved on this report (0 otherwise)
- `total-reports` - Caller's updated total report count for this practice

**Errors:**
- `ERR-CONTRACT-PAUSED (u107)` - The contract is currently paused
- `ERR-PRACTICE-NOT-FOUND (u103)` - No practice exists with the given ID
- `ERR-NOT-REGISTERED (u102)` - Caller is not a registered or active participant
- `ERR-PRACTICE-INACTIVE (u104)` - Practice is not in ACTIVE status
- `ERR-ALREADY-REPORTED (u106)` - Cooldown period has not elapsed since the last report

**Access:** Registered participants

---

#### `transfer`

Transfers SUST tokens from the sender to a recipient. Implements the SIP-010 fungible token transfer interface. The transaction sender must match the `sender` parameter.

**Parameters:**

| Parameter   | Type                      | Description                                     |
|-------------|---------------------------|-------------------------------------------------|
| `amount`    | `uint`                    | Amount of micro-SUST to transfer                |
| `sender`    | `principal`               | Token sender (must equal `tx-sender`)           |
| `recipient` | `principal`               | Token recipient                                 |
| `memo`      | `(optional (buff 34))`    | Optional transfer memo                          |

**Returns:** `(response bool uint)`

**Errors:**
- `ERR-NOT-AUTHORIZED (u100)` - `tx-sender` does not match the `sender` parameter
- `ERR-INVALID-PARAMS (u108)` - Amount is zero
- `ERR-TRANSFER-FAILED (u109)` - Insufficient balance or other transfer failure

**Access:** Any principal (must own the tokens)

---

#### `update-practice-benchmark`

Updates the benchmark target and base reward for an existing eco-practice. Can be applied to practices in any status. Changes take effect immediately for all future reports.

**Parameters:**

| Parameter       | Type   | Description                                          |
|-----------------|--------|------------------------------------------------------|
| `practice-id`   | `uint` | ID of the practice to update                         |
| `new-benchmark` | `uint` | New report count threshold for the benchmark         |
| `new-reward`    | `uint` | New micro-SUST base reward per report (max: 1,000,000,000) |

**Returns:** `(response bool uint)`

**Errors:**
- `ERR-NOT-AUTHORIZED (u100)` - Caller is not the contract owner
- `ERR-PRACTICE-NOT-FOUND (u103)` - No practice exists with the given ID
- `ERR-INVALID-PARAMS (u108)` - new-benchmark is zero, new-reward is zero, or new-reward exceeds maximum

**Access:** Contract owner only

---

#### `deactivate-practice`

Sets a practice to INACTIVE status, immediately halting new reports. Can be applied to practices in ACTIVE or PENDING status.

**Parameters:**

| Parameter     | Type   | Description                     |
|---------------|--------|---------------------------------|
| `practice-id` | `uint` | ID of the practice to deactivate|

**Returns:** `(response bool uint)`

**Errors:**
- `ERR-NOT-AUTHORIZED (u100)` - Caller is not the contract owner
- `ERR-PRACTICE-NOT-FOUND (u103)` - No practice exists with the given ID

**Access:** Contract owner only

---

#### `reactivate-practice`

Restores an INACTIVE practice to ACTIVE status, allowing new reports to be submitted.

**Parameters:**

| Parameter     | Type   | Description                      |
|---------------|--------|----------------------------------|
| `practice-id` | `uint` | ID of the practice to reactivate |

**Returns:** `(response bool uint)`

**Errors:**
- `ERR-NOT-AUTHORIZED (u100)` - Caller is not the contract owner
- `ERR-PRACTICE-NOT-FOUND (u103)` - No practice exists with the given ID

**Access:** Contract owner only

---

#### `set-contract-active`

Pauses or resumes the entire protocol. When paused, all state-modifying calls revert with `ERR-CONTRACT-PAUSED`. Read-only queries continue to function normally.

**Parameters:**

| Parameter | Type   | Description                              |
|-----------|--------|------------------------------------------|
| `active`  | `bool` | `true` to resume, `false` to pause       |

**Returns:** `(response bool uint)`

**Errors:**
- `ERR-NOT-AUTHORIZED (u100)` - Caller is not the contract owner

**Access:** Contract owner only

---

### Read-Only Functions

Read-only functions do not modify state and can be called without a transaction.

---

#### `get-eco-practice`

Returns the full details of an eco-practice by its ID.

**Parameters:** `(practice-id uint)`

**Returns:** `(optional { name, description, benchmark-target, base-reward, status, total-reports, unique-participants, created-by, created-at-block })`

---

#### `get-participant-profile`

Returns the profile data for a registered participant.

**Parameters:** `(participant principal)`

**Returns:** `(optional { registered-at-block, total-reports, total-rewards-earned, benchmarks-achieved, active })`

---

#### `get-practice-report`

Returns a participant's reporting history for a specific practice.

**Parameters:** `(participant principal)` `(practice-id uint)`

**Returns:** `(optional { report-count, last-reported-block, rewards-claimed, benchmark-achieved })`

---

#### `get-community-benchmark`

Returns aggregated community benchmark statistics for a practice, including the adoption rate and average reports per participant.

**Parameters:** `(practice-id uint)`

**Returns:** `(optional { practice-name, benchmark-target, total-reports, unique-participants, status, avg-reports-per-participant })`

---

#### `get-practice-votes`

Returns the current yes and no vote tallies for a practice.

**Parameters:** `(practice-id uint)`

**Returns:** `(optional { yes-votes: uint, no-votes: uint })`

---

#### `has-voted`

Returns whether a principal has already cast a vote on a given practice.

**Parameters:** `(voter principal)` `(practice-id uint)`

**Returns:** `bool`

---

#### `get-balance`

SIP-010: Returns the SUST token balance for an account in micro-SUST.

**Parameters:** `(account principal)`

**Returns:** `(response uint uint)`

---

#### `get-total-supply`

SIP-010: Returns the total circulating supply of SUST tokens in micro-SUST.

**Parameters:** None

**Returns:** `(response uint uint)`

---

#### `get-name`

SIP-010: Returns the token name.

**Parameters:** None

**Returns:** `(response (string-ascii 32) uint)` - `"SustainToken"`

---

#### `get-symbol`

SIP-010: Returns the token symbol.

**Parameters:** None

**Returns:** `(response (string-ascii 32) uint)` - `"SUST"`

---

#### `get-decimals`

SIP-010: Returns the number of decimal places used by SUST.

**Parameters:** None

**Returns:** `(response uint uint)` - `u6`

---

#### `get-token-uri`

SIP-010: Returns the URI for off-chain token metadata.

**Parameters:** None

**Returns:** `(response (optional (string-utf8 256)) uint)`

---

#### `get-practice-count`

Returns the total number of eco-practices ever registered (including inactive and pending ones).

**Parameters:** None

**Returns:** `uint`

---

#### `get-total-participants`

Returns the total number of registered participants.

**Parameters:** None

**Returns:** `uint`

---

#### `get-total-tokens-distributed`

Returns the cumulative micro-SUST minted as rewards since contract deployment.

**Parameters:** None

**Returns:** `uint`

---

#### `is-participant-registered`

Returns whether a given principal is a registered participant.

**Parameters:** `(participant principal)`

**Returns:** `bool`

---

#### `is-contract-active`

Returns whether the contract is currently active (not paused).

**Parameters:** None

**Returns:** `bool`

---

#### `has-achieved-benchmark`

Returns whether a participant has achieved the benchmark for a specific practice.

**Parameters:** `(participant principal)` `(practice-id uint)`

**Returns:** `bool`

---

#### `get-protocol-stats`

Returns a high-level summary of protocol-wide statistics in a single call.

**Parameters:** None

**Returns:** `{ total-practices: uint, total-participants: uint, total-tokens-distributed: uint, contract-active: bool }`

---

## Error Codes

| Code | Constant               | Trigger Condition                                                 |
|------|------------------------|-------------------------------------------------------------------|
| u100 | ERR-NOT-AUTHORIZED     | Caller is not permitted to perform the action                     |
| u101 | ERR-ALREADY-REGISTERED | Caller has already registered as a participant                    |
| u102 | ERR-NOT-REGISTERED     | Caller has not registered as a participant                        |
| u103 | ERR-PRACTICE-NOT-FOUND | No eco-practice exists with the supplied ID                       |
| u104 | ERR-PRACTICE-INACTIVE  | The practice is not in the required status for the operation      |
| u105 | ERR-ALREADY-VOTED      | Caller has already voted on this practice                         |
| u106 | ERR-ALREADY-REPORTED   | Cooldown period has not elapsed since the participant's last report for this practice |
| u107 | ERR-CONTRACT-PAUSED    | The contract has been paused by the owner                         |
| u108 | ERR-INVALID-PARAMS     | One or more parameters failed validation                          |
| u109 | ERR-TRANSFER-FAILED    | The token transfer could not be completed                         |

---

## Deployment Guide

### Local Development (Devnet)

The Devnet configuration in `settings/Devnet.toml` is pre-configured with funded test accounts. Use the Clarinet console or the test suite for local development.

```bash
cd SustainChain_contract

# Open an interactive Clarinet console against a simulated chain
clarinet console

# Or run the full test suite
npm test
```

### Testnet Deployment

1. Edit `settings/Testnet.toml` and replace the placeholder mnemonic with a funded Testnet wallet mnemonic.

2. Deploy the contract using Clarinet:

```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Confirm the deployment by checking the transaction on the [Stacks Testnet Explorer](https://explorer.hiro.so/?chain=testnet).

### Mainnet Deployment

> **Warning:** Mainnet deployments involve real STX. Review all contract logic and parameter values thoroughly before proceeding.

1. Edit `settings/Mainnet.toml` and replace the placeholder mnemonic with your funded Mainnet wallet mnemonic. Never commit this file with a real mnemonic to version control.

```toml
[network]
name = "mainnet"
stacks_node_rpc_address = "https://api.hiro.so"
deployment_fee_rate = 10

[accounts.deployer]
mnemonic = "<YOUR PRIVATE MAINNET MNEMONIC HERE>"
```

2. Generate and review the deployment plan:

```bash
clarinet deployments generate --mainnet
```

3. Apply the deployment:

```bash
clarinet deployments apply --mainnet
```

4. Verify the contract on the [Stacks Mainnet Explorer](https://explorer.hiro.so/).

### Post-Deployment Setup

After deploying to any network, the deploying address becomes `CONTRACT-OWNER` and is the only principal authorized to call admin functions. The recommended initialization sequence is:

1. Call `add-eco-practice` to register initial eco-practices.
2. Have community members call `register-participant`.
3. Have registered participants call `vote-on-practice` to activate practices.
4. Monitor `get-protocol-stats` to track adoption.

---

## Security Notes

**Centralized Admin Role**
The contract designates the deployer address as `CONTRACT-OWNER` at deployment time via `tx-sender`. This address holds exclusive control over adding practices, updating reward parameters, deactivating or reactivating practices, and pausing the contract. Losing access to this key means losing administrative control permanently.

**Token Minting is Unbounded**
SUST tokens are minted on demand through `report-eco-practice`. There is no hard cap on total supply. Reward parameters should be chosen carefully to avoid excessive inflation. The `MAX-REWARD-PER-PRACTICE` constant (1,000 SUST per report) limits the per-report ceiling but does not constrain the total number of reports.

**Benchmark Bonus Race Condition**
The 2x benchmark bonus is awarded the first time a participant's report count reaches or exceeds the `benchmark-target`. If `update-practice-benchmark` lowers the target, participants who have already exceeded the new target but have `benchmark-achieved: false` will receive the bonus on their next report. Plan benchmark target changes accordingly.

**Voting Sybil Resistance**
The voting mechanism requires prior participant registration but does not apply any stake-based or identity-based weighting. A party who registers multiple accounts can cast multiple approval votes. The `MIN-VOTES-TO-ACTIVATE` threshold of 3 is a minimal safeguard. For higher-value deployments, consider extending the voting logic with stricter anti-sybil measures before deployment.

**Cooldown Enforcement**
The 144-block reporting cooldown is enforced per-participant per-practice using block height comparisons. Stacks block times can vary; the ~1 day estimate is based on the 10-minute target block time. The cooldown cannot be bypassed through contract calls but is not a substitute for off-chain verification of real-world practice adoption.

**Contract Pause Mechanism**
The `set-contract-active` function allows the owner to halt all state-modifying operations immediately. This is a safety mechanism for incident response. Users cannot report, vote, or register while the contract is paused. Read-only queries remain functional.

**No Upgradeability**
The contract is not upgradeable. Deployed logic is permanent. Thoroughly audit the contract and validate all constant values before mainnet deployment, as parameters such as `MIN-VOTES-TO-ACTIVATE`, `REPORT-COOLDOWN-BLOCKS`, and `BENCHMARK-BONUS-MULTIPLIER` cannot be changed after deployment.

**Mnemonic Security**
The `settings/Mainnet.toml` file contains a placeholder for a deployment mnemonic. Never store real mnemonics in version-controlled files. Use environment variables or a secrets manager to inject credentials at deploy time, and confirm that `settings/Mainnet.toml` is listed in `.gitignore`.
