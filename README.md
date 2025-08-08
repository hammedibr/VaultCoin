# VaultCoin Protocol

[![Clarity Version](https://img.shields.io/badge/Clarity-3.0-blue.svg)](https://docs.stacks.co/clarity/)
[![License](https://img.shields.io/badge/License-ISC-green.svg)](LICENSE)
[![Tests](https://img.shields.io/badge/Tests-Vitest-yellow.svg)](tests/)

## Overview

VaultCoin is a next-generation Bitcoin-collateralized synthetic asset platform built on the Stacks blockchain. The protocol enables users to unlock the productive potential of their Bitcoin holdings by creating over-collateralized debt positions (CDPs) to mint synthetic USD stablecoins while maintaining exposure to Bitcoin's price appreciation.

### Key Features

- 🔒 **Bitcoin-Collateralized Vaults**: Lock BTC as collateral to mint synthetic USD stablecoins
- 📊 **Dynamic Risk Management**: Automated liquidation system with conservative 150% minimum collateral ratio
- 💰 **Real-time Interest Accrual**: Block-based compound interest calculations
- 🔮 **Oracle-Powered Price Feeds**: Staleness protection with 24-hour validity windows
- ⏸️ **Emergency Controls**: Pause functionality for critical situations
- 🛡️ **Autonomous Liquidations**: 120% liquidation threshold with 10% liquidation penalty
- 💎 **Bitcoin Security**: Leverages Stacks' unique Bitcoin settlement model

## Architecture

### Core Components

1. **Collateralized Debt Positions (CDPs)**: Users deposit BTC to mint vault-usd tokens
2. **Liquidation Engine**: Autonomous system protecting protocol solvency
3. **Interest Accrual System**: Dynamic APR based on utilization
4. **Oracle System**: Price feeds with built-in staleness protection
5. **Emergency Controls**: Protocol pause functionality

### Risk Parameters

| Parameter | Value | Description |
|-----------|--------|-------------|
| Minimum Collateral Ratio | 150% | Required overcollateralization |
| Liquidation Threshold | 120% | Point at which positions become liquidatable |
| Liquidation Penalty | 10% | Incentive for liquidators |
| Minimum Loan Amount | 100 vault-usd | Minimum debt position size |
| Interest Rate | ~10% APR | Dynamic rate (0.0005% per block) |
| Price Feed Validity | 24 hours | Maximum age for price data |

## Contract Functions

### Core Protocol Functions

#### `open-vault`

```clarity
(define-public (open-vault (btc-collateral uint) (mint-amount uint)))
```

Creates a new vault or adds to existing position by depositing BTC collateral and minting vault-usd tokens.

**Parameters:**

- `btc-collateral`: Amount of BTC collateral to deposit (in satoshis)
- `mint-amount`: Amount of vault-usd tokens to mint

**Requirements:**

- Minimum loan amount: 100 vault-usd
- Must maintain 150% collateralization ratio
- Protocol must not be paused

#### `deposit-collateral`

```clarity
(define-public (deposit-collateral (btc-amount uint)))
```

Adds additional BTC collateral to existing vault position.

#### `repay-loan`

```clarity
(define-public (repay-loan (repay-amount uint)))
```

Repays outstanding debt by burning vault-usd tokens. Full repayment closes the vault.

#### `withdraw-collateral`

```clarity
(define-public (withdraw-collateral (btc-amount uint)))
```

Withdraws BTC collateral while maintaining minimum collateralization requirements.

#### `liquidate-vault`

```clarity
(define-public (liquidate-vault (target-user principal)))
```

Liquidates undercollateralized positions. Liquidator burns debt tokens and receives collateral minus penalty.

### Administrative Functions

#### `transfer-ownership`

```clarity
(define-public (transfer-ownership (new-owner principal)))
```

Transfers protocol ownership (owner only).

#### `emergency-pause`

```clarity
(define-public (emergency-pause (paused bool)))
```

Pauses/unpauses protocol operations (owner only).

#### `update-oracle-price`

```clarity
(define-public (update-oracle-price (price uint) (timestamp uint)))
```

Updates BTC price feed (owner only).

### Read-Only Functions

#### `get-user-position`

```clarity
(define-read-only (get-user-position (user principal)))
```

Returns user's vault position details.

#### `get-health-ratio`

```clarity
(define-read-only (get-health-ratio (user principal)))
```

Calculates position health ratio (collateral value / debt * 100).

#### `get-protocol-metrics`

```clarity
(define-read-only (get-protocol-metrics))
```

Returns global protocol statistics.

#### `get-current-btc-price`

```clarity
(define-read-only (get-current-btc-price))
```

Gets current BTC price with staleness check.

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u1000 | ERR-NOT-AUTHORIZED | Caller not authorized for operation |
| u1001 | ERR-INSUFFICIENT-COLLATERAL | Insufficient collateral for operation |
| u1002 | ERR-POSITION-NOT-FOUND | User has no active vault position |
| u1003 | ERR-UNDERCOLLATERALIZED | Position would become undercollateralized |
| u1004 | ERR-MINIMUM-LOAN-REQUIRED | Loan amount below minimum threshold |
| u1005 | ERR-INSUFFICIENT-DEBT | Insufficient debt to repay |
| u1006 | ERR-PRICE-EXPIRED | Price feed data is stale |
| u1007 | ERR-PROTOCOL-PAUSED | Protocol operations are paused |
| u1008 | ERR-INVALID-AMOUNT | Invalid amount provided |
| u1009 | ERR-NO-PRICE-DATA | No price data available |

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Stacks development toolkit
- [Node.js](https://nodejs.org/) - JavaScript runtime
- [Vitest](https://vitest.dev/) - Testing framework

### Installation

1. Clone the repository:

```bash
git clone https://github.com/hammedibr/VaultCoin.git
cd VaultCoin
```

1. Install dependencies:

```bash
npm install
```

1. Check contract syntax:

```bash
clarinet check
```

### Development

#### Running Tests

```bash
# Run all tests
npm test

# Run tests with coverage and cost analysis
npm run test:report

# Watch mode for development
npm run test:watch
```

#### Contract Validation

```bash
# Check contract syntax
clarinet check

# Format contracts
clarinet fmt --in-place
```

#### Local Development

```bash
# Start local devnet
clarinet integrate

# Deploy to local testnet
clarinet deploy --testnet
```

## Usage Examples

### Opening a Vault

```javascript
// Deposit 1 BTC (100M satoshis) and mint 30,000 vault-usd
const result = await simnet.callPublicFn(
  "vault-coin",
  "open-vault",
  [Cl.uint(100000000), Cl.uint(3000000000000)],
  address1
);
```

### Checking Position Health

```javascript
const healthRatio = await simnet.callReadOnlyFn(
  "vault-coin",
  "get-health-ratio",
  [Cl.principal(address1)],
  address1
);
```

### Liquidating Undercollateralized Position

```javascript
const liquidation = await simnet.callPublicFn(
  "vault-coin",
  "liquidate-vault",
  [Cl.principal(targetAddress)],
  liquidatorAddress
);
```

## Security Considerations

### Risk Management

- **Conservative Collateralization**: 150% minimum ratio provides safety buffer
- **Liquidation Threshold**: 120% threshold allows for price volatility
- **Interest Accrual**: Continuous compounding prevents debt growth from outpacing collateral
- **Oracle Protection**: Price feed staleness checks prevent stale data exploitation

### Emergency Procedures

- Protocol pause functionality for critical situations
- Owner controls for price feed updates
- Transparent liquidation process with penalty incentives

### Audit Recommendations

- Oracle price feed verification
- Interest calculation accuracy
- Liquidation logic testing
- Access control validation

## Contributing

We welcome contributions from the community! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write comprehensive tests
4. Follow Clarity coding standards
5. Submit a pull request

### Development Guidelines

- All functions must be thoroughly tested
- Follow existing code style and patterns
- Document complex logic with comments
- Ensure gas efficiency in implementations

## License

This project is licensed under the ISC License - see the [LICENSE](LICENSE) file for details.

## Roadmap

### Phase 1 (Current)

- [x] Core vault functionality
- [x] Interest accrual system
- [x] Liquidation engine
- [x] Basic testing suite

### Phase 2 (Planned)

- [ ] Multi-collateral support
- [ ] Governance token integration
- [ ] Advanced liquidation strategies
- [ ] Cross-chain bridge integration

### Phase 3 (Future)

- [ ] Automated vault strategies
- [ ] Insurance fund implementation
- [ ] Advanced risk analytics
- [ ] Mobile application interface

## Support

For questions, issues, or contributions:

- 📧 Email: [Your Contact Email]
- 💬 Discord: [Community Link]
- 🐛 Issues: [GitHub Issues](https://github.com/hammedibr/VaultCoin/issues)
- 📖 Documentation: [Link to detailed docs]

## Acknowledgments

- Stacks Foundation for the Clarity language
- Bitcoin community for security model inspiration
- MakerDAO for CDP design patterns
- Clarinet team for development tools
