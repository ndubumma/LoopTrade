# LoopTrade

A smart contract system for executing periodic token swaps on the Stacks blockchain based on predefined market conditions.

## Overview

LoopTrade enables users to automate recurring token swaps with built-in price protection and interval controls. The contract allows users to create trading loops that execute swaps between two SIP-010 compliant tokens at specified intervals, only when price conditions fall within acceptable ranges.

## Features

- **Automated Periodic Swaps**: Execute token swaps at predefined block intervals
- **Price Range Protection**: Define minimum and maximum price ratios to ensure favorable swap conditions
- **Multi-Trade Management**: Create and manage multiple independent trading loops per user
- **Cooldown Mechanism**: Configurable block intervals between swaps to prevent over-trading
- **Active/Inactive Toggle**: Pause and resume trades without deleting configurations
- **Parameter Updates**: Modify trade parameters including amount, price ranges, and intervals
- **Protocol Fee System**: Built-in fee mechanism (default 0.25%) for protocol sustainability
- **SIP-010 Compatibility**: Works with any SIP-010 compliant tokens on Stacks
- **Trade History Tracking**: Records total swaps executed per trade configuration

## Technical Specifications

### Contract Details

- **Name**: LoopTrade
- **Version**: 1.0.0
- **Language**: Clarity
- **Blockchain**: Stacks
- **Clarity Version**: 2
- **Epoch**: 2.5

### Data Structures

#### Trade Configuration
```clarity
{
  owner: principal,
  token-a: principal,
  token-b: principal,
  amount-per-swap: uint,
  min-price-ratio: uint,      // Scaled by 1e6
  max-price-ratio: uint,      // Scaled by 1e6
  interval-blocks: uint,
  last-swap-block: uint,
  total-swaps: uint,
  is-active: bool
}
```

#### Price Ratio Scaling
Price ratios are scaled by 1,000,000 (1e6) for precision. For example:
- A price of 1.5 token-b per token-a = 1,500,000
- A price of 0.5 token-b per token-a = 500,000

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller is not authorized for this action |
| u101 | ERR-INVALID-PARAMS | Invalid parameters provided |
| u102 | ERR-TRADE-INACTIVE | Trade is not active |
| u103 | ERR-INSUFFICIENT-BALANCE | Insufficient token balance |
| u104 | ERR-SWAP-FAILED | Swap execution failed |
| u105 | ERR-TRADE-NOT-FOUND | Trade ID does not exist |
| u106 | ERR-MIN-PRICE-NOT-MET | Current price below minimum acceptable price |
| u107 | ERR-MAX-PRICE-EXCEEDED | Current price above maximum acceptable price |
| u108 | ERR-COOLDOWN-ACTIVE | Insufficient blocks elapsed since last swap |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- Node.js v14 or higher (for testing)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd LoopTrade
```

2. Navigate to the contract directory:
```bash
cd LoopTrade_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
clarinet test
```

5. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Creating a Trade Loop

Create a recurring swap configuration from token-a to token-b:

```clarity
(contract-call? .LoopTrade create-trade
  'SP2...<token-a-contract>    ;; Token A principal
  'SP3...<token-b-contract>    ;; Token B principal
  u1000000                      ;; Amount per swap (1 token with 6 decimals)
  u900000                       ;; Min price ratio (0.9)
  u1100000                      ;; Max price ratio (1.1)
  u144                          ;; Interval (144 blocks ≈ 24 hours)
)
```

### Executing a Swap

Execute a swap for an existing trade (checks all conditions):

```clarity
(contract-call? .LoopTrade execute-swap
  u0              ;; Trade ID
  u1000000        ;; Current price ratio (1.0)
)
```

### Updating Trade Parameters

Modify parameters of an existing trade:

```clarity
(contract-call? .LoopTrade update-trade-params
  u0              ;; Trade ID
  u2000000        ;; New amount per swap
  u950000         ;; New min price ratio
  u1050000        ;; New max price ratio
  u288            ;; New interval (≈ 48 hours)
)
```

### Pausing/Resuming a Trade

Toggle the active status of a trade:

```clarity
(contract-call? .LoopTrade toggle-trade-status u0)
```

### Querying Trade Information

Get trade configuration details:

```clarity
(contract-call? .LoopTrade get-trade u0)
```

Get user's trade by index:

```clarity
(contract-call? .LoopTrade get-user-trade tx-sender u0)
```

Check if a swap can be executed:

```clarity
(contract-call? .LoopTrade can-execute-swap u0)
```

Get the next available swap block:

```clarity
(contract-call? .LoopTrade get-next-swap-block u0)
```

## Contract Functions Documentation

### Public Functions

#### create-trade
Creates a new trade configuration for periodic swaps.

**Parameters:**
- `token-a` (principal): Source token contract
- `token-b` (principal): Destination token contract
- `amount-per-swap` (uint): Amount of token-a to swap each time
- `min-price-ratio` (uint): Minimum acceptable price (scaled by 1e6)
- `max-price-ratio` (uint): Maximum acceptable price (scaled by 1e6)
- `interval-blocks` (uint): Minimum blocks between swaps

**Returns:** `(response uint uint)` - Trade ID on success

**Validations:**
- Amount must be greater than 0
- Interval must be greater than 0
- Min price must be less than max price
- Token A and Token B must be different

#### execute-swap
Executes a swap if all conditions are met.

**Parameters:**
- `trade-id` (uint): ID of the trade to execute
- `current-price-ratio` (uint): Current market price (scaled by 1e6)

**Returns:** `(response {token-a, token-b, amount, price-ratio} uint)` - Swap details on success

**Validations:**
- Trade must be active
- Cooldown period must have elapsed
- Price must be within min/max range

#### toggle-trade-status
Activates or deactivates a trade.

**Parameters:**
- `trade-id` (uint): ID of the trade to toggle

**Returns:** `(response bool uint)` - New status on success

**Authorization:** Only trade owner

#### update-trade-params
Updates the parameters of an existing trade.

**Parameters:**
- `trade-id` (uint): ID of the trade to update
- `amount-per-swap` (uint): New swap amount
- `min-price-ratio` (uint): New minimum price
- `max-price-ratio` (uint): New maximum price
- `interval-blocks` (uint): New interval

**Returns:** `(response bool uint)` - Success boolean

**Authorization:** Only trade owner

#### set-protocol-fee
Updates the protocol fee percentage (contract owner only).

**Parameters:**
- `new-fee` (uint): New fee in basis points (max 500 = 5%)

**Returns:** `(response bool uint)` - Success boolean

**Authorization:** Only contract owner

### Read-Only Functions

#### get-trade
Retrieves trade configuration by ID.

**Parameters:**
- `trade-id` (uint): Trade ID to query

**Returns:** `(optional {...})` - Trade data or none

#### get-user-trade
Retrieves a user's trade by index.

**Parameters:**
- `owner` (principal): User's principal
- `index` (uint): Index in user's trade list

**Returns:** `(optional {...})` - Trade data or none

#### get-user-trade-count
Gets the total number of trades created by a user.

**Parameters:**
- `owner` (principal): User's principal

**Returns:** `uint` - Number of trades

#### get-protocol-fee
Returns the current protocol fee percentage.

**Returns:** `uint` - Fee in basis points

#### can-execute-swap
Checks if a swap can be executed based on time conditions.

**Parameters:**
- `trade-id` (uint): Trade ID to check

**Returns:** `bool` - True if cooldown has elapsed and trade is active

#### get-next-swap-block
Calculates the next block when a swap can be executed.

**Parameters:**
- `trade-id` (uint): Trade ID to query

**Returns:** `(response uint uint)` - Block height on success

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p testnet
```

3. Verify deployment:
```bash
clarinet deployments check -p testnet
```

### Mainnet Deployment

1. Review and configure `settings/Mainnet.toml`

2. Ensure thorough testing on testnet first

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p mainnet
```

4. Verify contract on Stacks Explorer

### Post-Deployment

1. Verify contract is accessible and functional
2. Test with small amounts initially
3. Document deployed contract address
4. Set appropriate protocol fee if needed
5. Monitor initial trades closely

## Security Notes

### Important Considerations

1. **Price Oracle Dependency**: This contract does not include price oracle integration. The `execute-swap` function requires manual price input, making it vulnerable to price manipulation if not properly integrated with a reliable price feed.

2. **External Integration Required**: The contract validates swap conditions but does not execute actual token transfers. Integration with a DEX protocol is required for complete functionality.

3. **Authorization Controls**:
   - Only trade owners can modify or toggle their trades
   - Only contract owner can update protocol fees
   - No emergency pause mechanism for contract owner

4. **Price Ratio Precision**: All price ratios use 1e6 scaling. Ensure proper calculation when setting price bounds to avoid unintended swap conditions.

5. **No Token Recovery**: The contract does not hold tokens. Ensure proper token approval and balance before executing swaps through integrated systems.

6. **Cooldown Enforcement**: The interval-blocks parameter uses Stacks block time (approximately 10 minutes per block). Plan intervals accordingly.

7. **No Maximum Trade Limit**: Users can create unlimited trades. Monitor gas costs for users with many active trades.

### Recommendations

- Always test with small amounts first
- Verify token contract addresses before creating trades
- Use conservative price ranges to avoid slippage
- Monitor block height for accurate swap timing
- Implement proper price oracle integration in production
- Consider multi-signature requirements for high-value trades
- Regular audits of active trades and parameters

## Development

### Project Structure

```
LoopTrade/
├── LoopTrade_contract/
│   ├── contracts/
│   │   └── LoopTrade.clar
│   ├── settings/
│   │   ├── Devnet.toml
│   │   ├── Testnet.toml
│   │   └── Mainnet.toml
│   ├── tests/
│   ├── Clarinet.toml
│   ├── package.json
│   └── tsconfig.json
└── README.md
```

### Testing

Run the test suite:
```bash
cd LoopTrade_contract
clarinet test
```

Run specific tests:
```bash
clarinet test --filter <test-name>
```

### Local Development

Start a local Clarinet console:
```bash
clarinet console
```

Check contract for errors:
```bash
clarinet check
```

## License

Please refer to the LICENSE file in the repository.

## Contributing

Contributions are welcome. Please submit pull requests with:
- Clear description of changes
- Test coverage for new features
- Documentation updates
- Security considerations

## Support

For issues, questions, or contributions, please refer to the repository's issue tracker.
