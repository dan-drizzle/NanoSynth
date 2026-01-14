# NanoSynth

Synthetic asset protocol minting nanotech exposure tokens backed by oracle-fed materials innovation indices and advanced manufacturing data feeds.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

NanoSynth is a decentralized synthetic asset protocol built on the Stacks blockchain using Clarity smart contracts. It enables users to mint NANO tokens that provide exposure to nanotech sector performance through a composite index derived from materials innovation indices and advanced manufacturing data feeds.

The protocol utilizes a collateralized debt position (CDP) model where users deposit STX as collateral to mint synthetic NANO tokens. The value of NANO tokens is pegged to the composite nanotech index, which is calculated from oracle-provided price feeds.

## Features

### Collateralized Debt Positions (CDPs)
- Deposit STX collateral to open positions
- Mint NANO synthetic tokens against collateral
- Withdraw excess collateral while maintaining minimum ratios
- Burn NANO tokens to reduce debt and free collateral

### Oracle-Fed Price Indices
- Materials innovation index feed with configurable weight (default 60%)
- Manufacturing data feed with configurable weight (default 40%)
- Composite nanotech index calculated from weighted averages
- Price staleness checks to ensure data freshness (~24 hour threshold)

### Liquidation Mechanism
- Automatic liquidation when positions fall below 120% collateral ratio
- 10% liquidation penalty to incentivize healthy collateralization
- Liquidators repay debt and receive discounted collateral

### Protocol Administration
- Owner-controlled oracle authorization
- Configurable index weights
- Protocol pause functionality for emergency situations

### SIP-010 Compliant Token
- Standard fungible token interface
- 6 decimal precision
- Transfer with optional memo support

## Technical Specifications

| Parameter | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Token Name | NanoSynth Token |
| Token Symbol | NANO |
| Decimals | 6 |
| Minimum Collateral Ratio | 150% |
| Liquidation Threshold | 120% |
| Liquidation Penalty | 10% |
| Price Staleness Threshold | 144 blocks (~24 hours) |
| Calculation Precision | 1,000,000 (6 decimals) |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_UNAUTHORIZED | Caller not authorized |
| u101 | ERR_INVALID_AMOUNT | Invalid amount provided |
| u102 | ERR_INSUFFICIENT_COLLATERAL | Not enough collateral |
| u103 | ERR_ORACLE_NOT_SET | Oracle address not configured |
| u104 | ERR_STALE_PRICE | Price data is outdated |
| u105 | ERR_POSITION_NOT_FOUND | User position does not exist |
| u106 | ERR_BELOW_MIN_COLLATERAL | Would breach minimum ratio |
| u107 | ERR_LIQUIDATION_NOT_ALLOWED | Position not liquidatable |
| u108 | ERR_INVALID_ORACLE | Invalid oracle address |
| u109 | ERR_TRANSFER_FAILED | STX transfer failed |
| u110 | ERR_MINT_FAILED | Token minting failed |
| u111 | ERR_BURN_FAILED | Token burning failed |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or later)
- [Node.js](https://nodejs.org/) (v16 or later)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/NanoSynth.git
cd NanoSynth
```

2. Install dependencies:
```bash
cd NanoSynth_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

Or using Vitest:
```bash
npm test
```

## Usage Examples

### Opening a Position and Minting NANO

```clarity
;; Step 1: Deposit STX collateral (e.g., 1000 STX = 1000000000 microSTX)
(contract-call? .NanoSynth deposit-collateral u1000000000)

;; Step 2: Mint NANO tokens against your collateral
;; Ensure you maintain at least 150% collateral ratio
(contract-call? .NanoSynth mint-synth u500000000)
```

### Checking Your Position

```clarity
;; Get your current position details
(contract-call? .NanoSynth get-position tx-sender)

;; Check your collateral ratio
(contract-call? .NanoSynth get-collateral-ratio tx-sender)
```

### Closing a Position

```clarity
;; Step 1: Burn your NANO tokens to clear debt
(contract-call? .NanoSynth burn-synth u500000000)

;; Step 2: Withdraw your collateral
(contract-call? .NanoSynth withdraw-collateral u1000000000)
```

### Liquidating an Undercollateralized Position

```clarity
;; Check if a position is liquidatable
(contract-call? .NanoSynth is-liquidatable 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; If true, liquidate the position (must have enough NANO to cover debt)
(contract-call? .NanoSynth liquidate-position 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Transferring NANO Tokens

```clarity
;; Transfer NANO tokens to another address
(contract-call? .NanoSynth transfer
    u1000000
    tx-sender
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    (some 0x48656C6C6F))  ;; Optional memo
```

## Contract Functions

### Oracle Management (Owner Only)

| Function | Parameters | Description |
|----------|------------|-------------|
| `set-materials-oracle` | `oracle: principal` | Set authorized oracle for materials index |
| `set-manufacturing-oracle` | `oracle: principal` | Set authorized oracle for manufacturing index |
| `update-materials-price` | `new-price: uint` | Update materials index price (oracle only) |
| `update-manufacturing-price` | `new-price: uint` | Update manufacturing index price (oracle only) |

### Collateral Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `deposit-collateral` | `amount: uint` | Deposit STX collateral to open/add to position |
| `withdraw-collateral` | `amount: uint` | Withdraw excess collateral (maintains min ratio) |

### Synthetic Asset Operations

| Function | Parameters | Description |
|----------|------------|-------------|
| `mint-synth` | `amount: uint` | Mint NANO tokens against collateral |
| `burn-synth` | `amount: uint` | Burn NANO tokens to reduce debt |
| `transfer` | `amount, sender, recipient, memo` | Transfer NANO tokens |

### Liquidation

| Function | Parameters | Description |
|----------|------------|-------------|
| `liquidate-position` | `target: principal` | Liquidate undercollateralized position |

### Administration (Owner Only)

| Function | Parameters | Description |
|----------|------------|-------------|
| `set-protocol-paused` | `paused: bool` | Pause or unpause the protocol |
| `set-index-weights` | `mat-weight, mfg-weight: uint` | Update index calculation weights |

### Read-Only Functions

| Function | Returns | Description |
|----------|---------|-------------|
| `get-nanotech-index-price` | `uint` | Current composite index price |
| `get-materials-price` | `{price, timestamp}` | Materials index data |
| `get-manufacturing-price` | `{price, timestamp}` | Manufacturing index data |
| `get-position` | `{collateral, minted-synth, last-update-block}` | User position details |
| `get-collateral-ratio` | `uint` | User's current collateral ratio |
| `is-liquidatable` | `bool` | Check if position can be liquidated |
| `get-protocol-stats` | `{total-collateral, total-synth, ...}` | Protocol-wide statistics |
| `get-name` | `string` | Token name |
| `get-symbol` | `string` | Token symbol |
| `get-decimals` | `uint` | Token decimals |
| `get-balance` | `uint` | Account token balance |
| `get-total-supply` | `uint` | Total token supply |
| `get-token-uri` | `string` | Token metadata URI |
| `is-paused` | `bool` | Protocol pause status |
| `get-min-collateral-ratio` | `uint` | Minimum collateral ratio |
| `get-liquidation-threshold` | `uint` | Liquidation threshold |

## Deployment Guide

### Local Development (Clarinet Devnet)

1. Start the Clarinet console:
```bash
cd NanoSynth_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your deployment settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Initialize oracles after deployment:
```clarity
;; Set oracle addresses (replace with actual addresses)
(contract-call? .NanoSynth set-materials-oracle 'ST1MATERIALS_ORACLE_ADDRESS)
(contract-call? .NanoSynth set-manufacturing-oracle 'ST1MANUFACTURING_ORACLE_ADDRESS)
```

### Mainnet Deployment

1. Ensure thorough testing on testnet
2. Configure `settings/Mainnet.toml` with production parameters
3. Deploy using:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

4. Post-deployment checklist:
   - Set oracle addresses
   - Initialize price feeds
   - Verify all read-only functions return expected values
   - Test a small position before public launch

## Security Notes

### Collateralization Risks
- Maintain collateral ratios well above the 150% minimum to avoid liquidation during price volatility
- Monitor positions regularly, especially during market turbulence
- The 120% liquidation threshold provides a 30% buffer before liquidation

### Oracle Dependencies
- The protocol relies on external oracles for price data
- Price staleness checks (144 blocks / ~24 hours) protect against stale data
- Oracle addresses are controlled by the contract owner

### Smart Contract Considerations
- The contract owner has significant privileges (oracle management, pausing, weight adjustment)
- Protocol can be paused in emergencies, which blocks new collateral deposits
- Liquidation penalty (10%) is retained by the protocol

### Best Practices
- Never deposit more collateral than you can afford to lose
- Understand the liquidation mechanism before opening positions
- Keep private keys secure and use hardware wallets for significant holdings
- Verify contract addresses before interacting

### Audit Status
- This contract should undergo professional security audits before mainnet deployment
- Review the Clarity code and understand all functions before use

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

For questions, issues, or contributions, please open an issue on the repository or contact the development team.
