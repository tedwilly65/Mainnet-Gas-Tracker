# Real-time Gas Estimator for Stacks Smart Contracts

A comprehensive Clarity smart contract that provides accurate gas cost estimation for Stacks blockchain operations. This contract helps developers optimize their smart contract interactions by predicting gas costs before execution.

## Features

- **Real-time Gas Estimation**: Get accurate gas cost predictions for any contract function call
- **Network Congestion Tracking**: Dynamic pricing based on current network conditions
- **Contract Analysis**: Automated profiling of smart contracts for better estimation accuracy
- **Batch Processing**: Estimate multiple function calls in a single transaction
- **Accuracy Tracking**: Compare estimated vs actual gas usage with detailed analytics
- **Subscription Tiers**: Flexible pricing model with different service levels
- **Historical Data**: Track estimation history and improve predictions over time

## Quick Start

### Deploy the Contract

```bash
clarinet deploy --network testnet
```

### Basic Usage

```clarity
;; Estimate gas for a function call
(contract-call? .real-time-gas estimate-gas 
  'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE.my-contract
  "transfer"
  "u1000,SP2HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE")
```

## API Reference

### Public Functions

#### `estimate-gas`
Estimate gas cost for a specific contract function call.

**Parameters:**
- `contract-address` (principal): Target contract address
- `function-name` (string-ascii 50): Function name to estimate
- `parameters` (string-ascii 1000): Function parameters as string

**Returns:**
```clarity
{
  estimation-id: uint,
  estimated-gas: uint,
  confidence-score: uint,
  network-congestion: uint,
  breakdown: {
    base-cost: uint,
    congestion-multiplier: uint,
    complexity-adjustment: uint
  }
}
```

#### `estimate-gas-batch`
Process multiple gas estimations in a single call (Premium users only).

**Parameters:**
- `calls` (list): List of contract calls to estimate

**Returns:** List of gas estimations

#### `update-actual-gas`
Update estimation with actual gas used after execution.

**Parameters:**
- `estimation-id` (uint): ID from previous estimation
- `actual-gas` (uint): Actual gas consumed

**Returns:**
```clarity
{
  accuracy: uint,
  gas-difference: uint,
  was-overestimate: bool
}
```

#### `analyze-contract`
Analyze a contract for gas usage patterns (Admin/Owner only).

**Parameters:**
- `contract-address` (principal): Contract to analyze

#### `subscribe`
Subscribe to premium service tier.

**Parameters:**
- `tier` (uint): Service tier (1-3)
- `duration` (uint): Subscription duration in blocks

### Read-Only Functions

#### `get-gas-estimate`
Get gas estimate without creating estimation record.

#### `get-network-status`
Get current network congestion and gas price information.

#### `get-user-stats`
Get user's estimation statistics and subscription info.

#### `get-estimation-history`
Retrieve specific estimation record.

#### `get-contract-profile`
Get analyzed contract profile data.

## Service Tiers

### Free Tier
- 100 API calls per period
- Basic gas estimation
- Standard support

### Premium Tier 1 ($1 STX/1000 blocks)
- 1,000 API calls per period
- Batch estimation support
- Priority processing

### Premium Tier 2 ($2 STX/1000 blocks)
- 5,000 API calls per period
- Advanced analytics
- Custom thresholds

### Premium Tier 3 ($3 STX/1000 blocks)
- 20,000 API calls per period
- White-label integration
- Dedicated support

## Network Congestion Levels

The contract automatically adjusts gas estimates based on network conditions:

- **Low (1.0x)**: Normal network activity
- **Medium (1.5x)**: Moderate congestion
- **High (2.0x)**: Heavy network usage
- **Extreme (3.0x)**: Network overload

## Gas Cost Components

### Base Costs (microSTX)
- Base execution: 1,000
- Storage write: 5,000
- Storage read: 1,000
- Transfer: 2,500
- Contract call: 3,000
- Loop iteration: 500

### Dynamic Adjustments
- Parameter complexity multiplier
- Contract verification bonus
- Historical accuracy weighting
- Network congestion scaling

## Error Codes

- `u100` - ERR_UNAUTHORIZED: Permission denied
- `u101` - ERR_INVALID_CONTRACT: Invalid contract or data
- `u102` - ERR_INVALID_FUNCTION: Function not found
- `u103` - ERR_ESTIMATION_FAILED: Unable to estimate
- `u104` - ERR_INSUFFICIENT_DATA: Not enough historical data
- `u105` - ERR_NETWORK_ERROR: Network communication error

## Integration Examples

### JavaScript/TypeScript

```typescript
import { StacksNetwork } from '@stacks/network';
import { callReadOnlyFunction } from '@stacks/transactions';

async function estimateGas(contractAddress: string, functionName: string) {
  const result = await callReadOnlyFunction({
    contractAddress: 'SP1234...real-time-gas',
    contractName: 'real-time-gas',
    functionName: 'get-gas-estimate',
    functionArgs: [
      principalCV(contractAddress),
      stringAsciiCV(functionName)
    ],
    network: new StacksTestnet()
  });
  
  return result;
}
```

### React Hook

```typescript
import { useContractCall } from '@stacks/connect-react';

function useGasEstimate(contractAddress: string, functionName: string) {
  const { doContractCall } = useContractCall();
  
  const estimateGas = async () => {
    return doContractCall({
      contractAddress: 'SP1234...real-time-gas',
      contractName: 'real-time-gas',
      functionName: 'estimate-gas',
      functionArgs: [
        principalCV(contractAddress),
        stringAsciiCV(functionName),
        stringAsciiCV('')
      ]
    });
  };
  
  return { estimateGas };
}
```

## Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet)
- [Node.js](https://nodejs.org/) (for testing)

### Setup

```bash
# Clone the repository
git clone <repository-url>
cd gas-estimator

# Install dependencies
npm install

# Run tests
clarinet test

# Deploy locally
clarinet integrate
```

### Testing

```bash
# Run all tests
npm test

# Run specific test suite
npm test -- --grep "Gas Estimation"

# Generate coverage report
npm run test:coverage
```

### Building

```bash
# Check contract syntax
clarinet check

# Generate deployment plan
clarinet deployment generate --testnet

# Deploy to testnet
clarinet deployment apply --testnet
```

## Architecture

### Data Structures

#### Contract Profiles
Stores analyzed contract metadata:
- Average gas cost
- Function count
- Complexity score
- Execution history
- Verification status

#### Function Gas Costs
Tracks per-function gas usage:
- Base cost
- Variable cost factors
- Complexity rating
- Historical averages

#### Network Metrics
Real-time network data:
- Transaction volume
- Average gas usage
- Congestion levels
- Price multipliers

#### User Statistics
Individual user tracking:
- Total estimations
- Accuracy rates
- Gas savings
- Subscription status

### Estimation Algorithm

1. **Base Cost Calculation**
   - Function-specific base cost
   - Parameter complexity analysis
   - Historical data weighting

2. **Network Adjustment**
   - Current congestion level
   - Dynamic price multipliers
   - Peak usage compensation

3. **Confidence Scoring**
   - Execution history depth
   - Contract verification status
   - Data recency factors

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

### Code Style

- Follow Clarity best practices
- Use descriptive function names
- Include comprehensive comments
- Maintain test coverage >90%

## Security Considerations

- Admin functions are protected by owner checks
- User data is isolated by principal
- Rate limiting prevents abuse
- Input validation on all parameters
- Safe arithmetic operations throughout

## License

MIT License - see LICENSE file for details.

## Support

- Documentation: [docs link]
- Issues: [GitHub Issues]
- Discord: [Community Discord]
- Email: support@gasestimator.com

## Roadmap

- [ ] Cross-chain estimation support
- [ ] Machine learning prediction models
- [ ] GraphQL API integration
- [ ] Mobile SDK development
- [ ] Enterprise analytics dashboard