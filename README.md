# InflationHedge

A synthetic assets smart contract providing exposure to inflation-protected securities and real return instruments on the Stacks blockchain.

## 📋 Overview

InflationHedge enables users to mint synthetic inflation-protected assets backed by STX collateral, providing exposure to real return instruments that hedge against inflation. The protocol supports two types of synthetic assets:

- **Synthetic TIPS** (Treasury Inflation-Protected Securities)
- **Synthetic Real Return Bonds**

## ✨ Features

- **Collateralized Minting**: Mint synthetic assets by depositing STX as collateral
- **Dual Asset Support**: Create both TIPS and Real Return Bond synthetic tokens
- **Dynamic Pricing**: Oracle-based price feeds with inflation factor adjustments
- **Liquidation Protection**: Automatic liquidation system for undercollateralized positions
- **Flexible Management**: Burn assets and withdraw collateral as needed
- **Risk Management**: Built-in collateralization ratios and safety checks

## 🔧 Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 2
- **Minimum Collateral Ratio**: 150%
- **Liquidation Threshold**: 120%
- **Liquidation Reward**: 5%
- **Base Inflation Rate**: 2% (200 basis points)

## 🚀 Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Stacks development environment
- Node.js (v18 or later)
- npm or yarn

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd InflationHedge
```

2. Navigate to the contract directory:
```bash
cd InflationHedge_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

## 📖 Usage Examples

### Minting Synthetic Assets

```clarity
;; Deposit 1000 STX and mint 500 synthetic TIPS
(contract-call? .InflationHedge mint-synthetic-assets u1000000000 u500000000 u0)

;; Deposit 2000 STX and mint both TIPS and Real bonds
(contract-call? .InflationHedge mint-synthetic-assets u2000000000 u300000000 u400000000)
```

### Burning Assets and Withdrawing Collateral

```clarity
;; Burn 100 TIPS and withdraw 200 STX
(contract-call? .InflationHedge burn-and-withdraw u100000000 u0 u200000000)

;; Close entire position
(contract-call? .InflationHedge burn-and-withdraw tips-amount real-amount stx-collateral)
```

### Checking Position Status

```clarity
;; Get user position details
(contract-call? .InflationHedge get-user-position 'SP1234567890ABCDEF)

;; Check collateralization ratio
(contract-call? .InflationHedge get-collateralization-ratio 'SP1234567890ABCDEF)

;; Get maximum mintable amounts for collateral
(contract-call? .InflationHedge get-max-mintable u1000000000)
```

## 📚 Contract Functions Documentation

### Public Functions

#### `mint-synthetic-assets`
Deposit STX collateral and mint synthetic assets.

**Parameters:**
- `stx-amount` (uint): Amount of STX to deposit as collateral
- `tips-amount` (uint): Amount of synthetic TIPS to mint
- `real-amount` (uint): Amount of synthetic Real bonds to mint

**Returns:** `{stx-deposited: uint, tips-minted: uint, real-minted: uint}`

#### `burn-and-withdraw`
Burn synthetic assets and withdraw STX collateral.

**Parameters:**
- `tips-amount` (uint): Amount of TIPS to burn
- `real-amount` (uint): Amount of Real bonds to burn
- `stx-withdraw` (uint): Amount of STX to withdraw

**Returns:** `{tips-burned: uint, real-burned: uint, stx-withdrawn: uint}`

#### `liquidate-position`
Liquidate an undercollateralized position.

**Parameters:**
- `user` (principal): Address of the user to liquidate

**Returns:** `{liquidated-user: principal, liquidation-reward: uint}`

### Read-Only Functions

#### `get-user-position`
Get detailed position information for a user.

#### `get-asset-price`
Get current price of a synthetic asset.

#### `get-collateralization-ratio`
Calculate the collateralization ratio for a user's position.

#### `is-position-safe`
Check if a position meets minimum collateral requirements.

#### `get-contract-stats`
Get overall contract statistics including total supply and locked collateral.

#### `get-max-mintable`
Calculate maximum mintable amounts for given collateral.

### Admin Functions

#### `set-contract-paused`
Pause/unpause contract operations (owner only).

#### `set-oracle-authorized`
Set authorized oracle address (owner only).

#### `update-asset-price`
Update asset prices (oracle only).

#### `update-inflation-rate`
Update base inflation rate (oracle only).

## 🚀 Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
::deploy_contracts
```

3. Interact with functions:
```clarity
(contract-call? .InflationHedge get-contract-stats)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --devnet
clarinet deployments apply --devnet
```

### Mainnet Deployment

1. Update `settings/Mainnet.toml` with production parameters

2. Deploy with proper security review:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## 🔒 Security Notes

### Risk Factors

- **Collateral Risk**: STX price volatility affects collateral value
- **Oracle Risk**: Price feed accuracy is critical for system stability
- **Liquidation Risk**: Positions may be liquidated if collateral ratio falls below 120%
- **Smart Contract Risk**: Potential bugs or vulnerabilities in contract code

### Best Practices

1. **Monitor Positions**: Regularly check collateralization ratios
2. **Maintain Buffers**: Keep collateral well above minimum requirements
3. **Oracle Validation**: Verify price feed accuracy before major operations
4. **Gradual Scaling**: Start with small positions to understand system behavior

### Audit Recommendations

- Formal verification of collateral calculations
- Oracle manipulation resistance testing
- Liquidation mechanism stress testing
- Economic model validation

## 📊 Contract Statistics

Current contract parameters:

- **Minimum Collateral Ratio**: 150%
- **Liquidation Threshold**: 120%
- **Precision Factor**: 10,000 (for ratio calculations)
- **Initial TIPS Price**: 1.0 STX
- **Initial Real Bond Price**: 1.1 STX

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## 📄 License

This project is licensed under the ISC License.

## ⚠️ Disclaimer

This software is provided "as is" without warranty. Users assume full responsibility for their use of the contract. Cryptocurrency investments carry inherent risks, and synthetic assets may not perfectly track their underlying instruments. Always conduct thorough research and consider your risk tolerance before participating.