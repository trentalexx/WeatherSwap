# WeatherSwap

On-chain derivatives oracle for weather events, enabling users to mint and trade synthetic positions on temperature, rainfall, and climate phenomena.

## Overview

WeatherSwap is a decentralized derivatives protocol built on the Stacks blockchain using Clarity smart contracts. It allows users to create synthetic positions (long/short) based on real-world weather data, enabling hedging and speculation on temperature, rainfall, and other climate phenomena.

## Features

- **Multi-Weather Oracle System**: Support for three types of weather data (temperature, rainfall, climate events)
- **Synthetic Position Trading**: Mint long and short positions on weather outcomes
- **Collateralized Positions**: All positions backed by collateral with a minimum 150% ratio
- **Flexible Expiry**: Time-based position expiration using block heights
- **Automated Settlement**: Calculate and distribute payouts based on oracle values at expiry
- **Oracle Management**: Register and manage multiple weather oracles across different locations
- **Authorization Controls**: Role-based access for oracle reporters and contract administration
- **Position Lifecycle Management**: Open, close, and settle positions with full state tracking
- **Historical Data**: Track oracle value changes over time
- **Protocol Fees**: Configurable fee structure (default 0.25%)

## Technical Specifications

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity v3
- **Contract Version**: 1.0.0
- **Minimum Collateral Ratio**: 150%
- **Default Protocol Fee**: 0.25% (25 basis points)
- **Maximum Protocol Fee**: 10% (1000 basis points)

### Weather Types

1. **Temperature** (type: 1) - Temperature measurements in specified units
2. **Rainfall** (type: 2) - Precipitation data
3. **Climate** (type: 3) - General climate phenomena and events

### Position Types

- **Long Position**: Profits when the final weather value exceeds the strike value
- **Short Position**: Profits when the final weather value falls below the strike value

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v18 or higher)
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd WeatherSwap
```

2. Navigate to the contract directory:
```bash
cd WeatherSwap_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract:
```bash
clarinet check
```

5. Run tests:
```bash
npm test
```

## Usage Examples

### Registering a Weather Oracle

```clarity
;; Register a temperature oracle for New York
(contract-call? .WeatherSwap register-oracle "New York, NY" u1)
;; Returns: (ok u0) - oracle-id 0
```

### Authorizing a Reporter

```clarity
;; Contract owner authorizes a reporter
(contract-call? .WeatherSwap authorize-reporter 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Updating Oracle Data

```clarity
;; Update oracle 0 with temperature value of 75 degrees
(contract-call? .WeatherSwap update-oracle u0 75)
```

### Minting a Position

```clarity
;; Mint a long position
;; oracle-id: 0
;; is-long: true
;; strike-value: 75 (temperature)
;; collateral: 1000 STX
;; size: 10 (multiplier)
;; expiry-blocks: 144 (approximately 1 day)
(contract-call? .WeatherSwap mint-position u0 true 75 u1000 u10 u144)
;; Returns: (ok u0) - position-id 0
```

### Checking Position Value

```clarity
;; Get current value of position 0
(contract-call? .WeatherSwap get-position-value u0)
```

### Settling a Position

```clarity
;; Settle position after expiry
(contract-call? .WeatherSwap settle-position u0)
;; Returns: (ok <payout-amount>)
```

### Closing a Position Early

```clarity
;; Close position before expiry to recover collateral
(contract-call? .WeatherSwap close-position u0)
;; Returns: (ok <collateral-amount>)
```

### Withdrawing Funds

```clarity
;; Withdraw settled funds
(contract-call? .WeatherSwap withdraw u1000)
```

## Contract Functions Documentation

### Read-Only Functions

#### `get-position (position-id uint)`
Returns position details for a given position ID.

**Returns**: `(optional position-data)`

#### `get-oracle (oracle-id uint)`
Returns oracle details for a given oracle ID.

**Returns**: `(optional oracle-data)`

#### `get-user-balance (user principal)`
Returns the balance of a user from settled positions.

**Returns**: `(response uint error)`

#### `get-oracle-value (oracle-id uint)`
Returns the current value of a weather oracle.

**Returns**: `(response int error)`

#### `get-position-value (position-id uint)`
Calculates the current value of a position based on current oracle data.

**Returns**: `(response uint error)`

#### `is-authorized-reporter (reporter principal)`
Checks if a principal is an authorized oracle reporter.

**Returns**: `bool`

#### `get-protocol-fee-rate`
Returns the current protocol fee rate in basis points.

**Returns**: `(response uint error)`

#### `owns-position (user principal) (position-id uint)`
Checks if a user owns a specific position.

**Returns**: `bool`

### Public Functions

#### Oracle Management

##### `register-oracle (location (string-ascii 50)) (weather-type uint)`
Registers a new weather oracle for a specific location and weather type.

**Authorization**: Contract owner or authorized reporter

**Parameters**:
- `location`: Geographic location identifier (max 50 characters)
- `weather-type`: Type of weather data (1=temperature, 2=rainfall, 3=climate)

**Returns**: `(response uint error)` - The new oracle ID

**Errors**:
- `ERR-NOT-AUTHORIZED (u100)`: Caller not authorized
- `ERR-INVALID-WEATHER-TYPE (u107)`: Invalid weather type specified

##### `update-oracle (oracle-id uint) (new-value int)`
Updates the current value of a weather oracle.

**Authorization**: Contract owner or the oracle's reporter

**Parameters**:
- `oracle-id`: ID of the oracle to update
- `new-value`: New weather value (can be negative for temperature)

**Returns**: `(response bool error)`

**Errors**:
- `ERR-NOT-AUTHORIZED (u100)`: Caller not authorized
- `ERR-ORACLE-NOT-FOUND (u104)`: Oracle does not exist or is inactive

##### `authorize-reporter (reporter principal)`
Authorizes a principal to report oracle data.

**Authorization**: Contract owner only

**Parameters**:
- `reporter`: Principal to authorize

**Returns**: `(response bool error)`

##### `revoke-reporter (reporter principal)`
Revokes oracle reporting authorization from a principal.

**Authorization**: Contract owner only

**Parameters**:
- `reporter`: Principal to revoke

**Returns**: `(response bool error)`

#### Position Management

##### `mint-position (oracle-id uint) (is-long bool) (strike-value int) (collateral uint) (size uint) (expiry-blocks uint)`
Creates a new synthetic position on a weather outcome.

**Parameters**:
- `oracle-id`: ID of the weather oracle to track
- `is-long`: true for long position, false for short position
- `strike-value`: The weather value to compare against at settlement
- `collateral`: Amount of collateral to lock (in micro-STX)
- `size`: Position size multiplier
- `expiry-blocks`: Number of blocks until expiry

**Returns**: `(response uint error)` - The new position ID

**Errors**:
- `ERR-ORACLE-NOT-FOUND (u104)`: Oracle does not exist
- `ERR-INSUFFICIENT-COLLATERAL (u102)`: Collateral is zero
- `ERR-INVALID-POSITION (u101)`: Size or expiry blocks is zero

##### `settle-position (position-id uint)`
Settles an expired position and credits payout to owner's balance.

**Parameters**:
- `position-id`: ID of the position to settle

**Returns**: `(response uint error)` - The payout amount

**Errors**:
- `ERR-POSITION-NOT-FOUND (u103)`: Position does not exist
- `ERR-POSITION-NOT-EXPIRED (u106)`: Position has not reached expiry
- `ERR-INVALID-POSITION (u101)`: Position already settled
- `ERR-ORACLE-NOT-FOUND (u104)`: Associated oracle not found

##### `close-position (position-id uint)`
Closes a position before expiry and returns collateral to owner.

**Authorization**: Position owner only

**Parameters**:
- `position-id`: ID of the position to close

**Returns**: `(response uint error)` - The collateral amount returned

**Errors**:
- `ERR-NOT-AUTHORIZED (u100)`: Caller is not position owner
- `ERR-POSITION-NOT-FOUND (u103)`: Position does not exist
- `ERR-POSITION-EXPIRED (u105)`: Position has already expired
- `ERR-INVALID-POSITION (u101)`: Position already settled

##### `withdraw (amount uint)`
Withdraws funds from user's balance (from settled positions).

**Parameters**:
- `amount`: Amount to withdraw (in micro-STX)

**Returns**: `(response uint error)` - The withdrawn amount

**Errors**:
- `ERR-INSUFFICIENT-BALANCE (u108)`: Insufficient balance

#### Admin Functions

##### `set-protocol-fee (new-fee uint)`
Updates the protocol fee rate.

**Authorization**: Contract owner only

**Parameters**:
- `new-fee`: New fee rate in basis points (max 1000 = 10%)

**Returns**: `(response bool error)`

**Errors**:
- `ERR-NOT-AUTHORIZED (u100)`: Caller is not contract owner
- `ERR-INVALID-POSITION (u101)`: Fee exceeds maximum (10%)

##### `deactivate-oracle (oracle-id uint)`
Deactivates an oracle, preventing further updates.

**Authorization**: Contract owner only

**Parameters**:
- `oracle-id`: ID of the oracle to deactivate

**Returns**: `(response bool error)`

**Errors**:
- `ERR-NOT-AUTHORIZED (u100)`: Caller is not contract owner
- `ERR-ORACLE-NOT-FOUND (u104)`: Oracle does not exist

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your testnet settings in `WeatherSwap_contract/settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

3. Note the contract address for interaction.

### Mainnet Deployment

1. Review and audit the contract thoroughly

2. Configure mainnet settings in `WeatherSwap_contract/settings/Mainnet.toml`

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Verify the deployment on a Stacks block explorer

### Post-Deployment Steps

1. **Authorize Reporters**: Call `authorize-reporter` for trusted oracle data providers
2. **Register Oracles**: Create oracles for desired locations and weather types
3. **Set Initial Parameters**: Configure protocol fee if different from default
4. **Initialize Oracle Data**: Update oracles with initial weather values
5. **Test Functionality**: Create test positions to verify proper operation

## Security Notes

### Smart Contract Security

- **Collateral Management**: All positions require collateral. The contract does not handle actual STX transfers - integration layer must handle token movements
- **Oracle Trust**: Weather data accuracy depends on authorized reporters. Use multiple independent oracle sources in production
- **Position Settlement**: Positions can only be settled after expiry. Early closure returns collateral without profit/loss
- **Authorization**: Only contract owner can authorize reporters and modify protocol parameters
- **Integer Overflow**: Clarity provides built-in overflow protection
- **Reentrancy**: Not applicable in Clarity (no external calls during execution)

### Best Practices

1. **Oracle Verification**: Always verify oracle data sources and reporter reputation
2. **Collateral Ratios**: Consider market volatility when setting position collateral
3. **Expiry Timing**: Choose appropriate expiry periods based on weather data update frequency
4. **Position Sizing**: Start with small position sizes to test system behavior
5. **Reporter Rotation**: Regularly review and rotate authorized reporters
6. **Fee Monitoring**: Monitor protocol fee impacts on position profitability
7. **Historical Analysis**: Use oracle history for backtesting strategies

### Known Limitations

- **No Automated Oracle Updates**: Requires manual or off-chain automation for oracle data updates
- **No STX Transfer Integration**: Contract manages state but requires wrapper for actual token transfers
- **Block Height Timing**: Expiry based on block height, not wall-clock time (approximately 10 minutes per block)
- **No Position Transfer**: Positions cannot be transferred between users (no secondary market)
- **Single Oracle Reference**: Each position references one oracle only
- **No Liquidation**: No mechanism for liquidating undercollateralized positions before expiry

### Audit Status

This contract has not undergone a professional security audit. Use at your own risk, especially on mainnet.

### Recommended Audits

Before mainnet deployment with significant value:
- Smart contract security audit
- Economic model review
- Oracle integration security review
- Access control verification
- Integration testing with actual STX transfers

## Testing

Run the test suite:

```bash
cd WeatherSwap_contract
npm test
```

Run tests with coverage:

```bash
npm run test:report
```

Watch mode for development:

```bash
npm run test:watch
```

## Project Structure

```
WeatherSwap/
├── README.md
└── WeatherSwap_contract/
    ├── Clarinet.toml          # Clarinet configuration
    ├── package.json           # Node dependencies
    ├── vitest.config.js       # Test configuration
    ├── contracts/
    │   └── WeatherSwap.clar   # Main smart contract
    ├── tests/                 # Test files
    ├── settings/
    │   ├── Devnet.toml       # Devnet settings
    │   ├── Testnet.toml      # Testnet settings
    │   └── Mainnet.toml      # Mainnet settings
    └── .vscode/              # VSCode configuration
```

## Error Codes

| Code | Name | Description |
|------|------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller not authorized for this operation |
| u101 | ERR-INVALID-POSITION | Invalid position parameters or state |
| u102 | ERR-INSUFFICIENT-COLLATERAL | Collateral amount too low |
| u103 | ERR-POSITION-NOT-FOUND | Position ID does not exist |
| u104 | ERR-ORACLE-NOT-FOUND | Oracle ID does not exist or inactive |
| u105 | ERR-POSITION-EXPIRED | Position has reached expiry |
| u106 | ERR-POSITION-NOT-EXPIRED | Position has not reached expiry yet |
| u107 | ERR-INVALID-WEATHER-TYPE | Invalid weather type specified |
| u108 | ERR-INSUFFICIENT-BALANCE | User balance too low for withdrawal |
| u109 | ERR-TRANSFER-FAILED | Token transfer operation failed |

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with a clear description

## License

[Specify your license here - e.g., MIT, Apache 2.0, etc.]

## Support

For questions, issues, or contributions:
- Open an issue on GitHub
- Review existing documentation
- Check test files for usage examples

## Disclaimer

This software is provided "as is" without warranty of any kind. Use at your own risk. Weather derivatives involve financial risk. This contract has not been audited and should not be used in production without proper security review.
