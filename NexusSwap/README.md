# NexusSwap

A decentralized exchange protocol built on the Stacks blockchain, secured by Bitcoin finality. NexusSwap implements a constant-product automated market maker (AMM) for trustless token swaps.

## Overview

NexusSwap enables users to:
- Deploy trading circuits for any token pair
- Energize circuits and earn trading fees
- Execute token swaps with slippage protection
- Deplete circuits and claim proportional shares

## Features

### Trading Circuits
- **Permissionless Creation**: Anyone can deploy a new circuit for any token pair
- **Constant Product Formula**: Uses the x*y=k pricing model for predictable swap rates
- **0.3% Trading Fee**: Accrues to liquidity providers

### Liquidity Management
- **Energize Circuit**: Deposit token pairs to earn NEXUS tokens
- **Deplete Circuit**: Burn NEXUS tokens to withdraw proportional assets
- **Slippage Protection**: Minimum output parameters prevent unfavorable trades

### Swap Functions
- **Bidirectional Swaps**: Trade token-source for token-target or vice versa
- **Project System**: Project transaction outputs before execution
- **MEV Protection**: Slippage limits guard against front-running

## Architecture

### State Variables
- `circuit-incrementor`: Tracks total number of circuits created

### Data Maps
- `nexus-circuits`: Stores circuit metadata and token capacities
- `nexus-allocations`: Tracks NEXUS token allocations per contributor
- `circuit-mapping`: Maps token pairs to circuit IDs

### Key Functions

#### Read-Only
- `get-circuit`: Retrieve circuit data by ID
- `get-nexus-allocation`: Check NEXUS token allocation for a contributor
- `identify-circuit`: Look up circuit ID by token pair
- `derive-amount-out`: Calculate swap output with fees applied
- `project-transaction`: Project transaction result before execution

#### Public
- `deploy-circuit`: Initialise a new trading circuit with seed amounts
- `energize-circuit`: Deposit assets and mint NEXUS tokens
- `deplete-circuit`: Burn NEXUS tokens and withdraw assets
- `transmit-source-to-target`: Execute token-source to token-target swap
- `transmit-target-to-source`: Execute token-target to token-source swap

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u300 | err-unauthorized | Caller lacks required permissions |
| u301 | err-paused | Contract operations are paused |
| u302 | err-insufficient-liquidity | Circuit lacks sufficient capacity |
| u303 | err-invalid-value | Invalid calculation result |
| u304 | err-slippage-exceeded | Output below minimum threshold |
| u305 | err-zero-amount | Zero amount provided |
| u306 | err-circuit-exists | Circuit already exists for token pair |
| u307 | err-circuit-not-found | Circuit does not exist |
| u308 | err-insufficient-balance | Insufficient NEXUS token balance |

## Usage Examples

### Deploying a Circuit
```clarity
(contract-call? .nexusswap deploy-circuit
  'SP2..token-source
  'SP2..token-target
  u1000000
  u1000000)
```

### Energizing a Circuit
```clarity
(contract-call? .nexusswap energize-circuit
  u0        ;; circuit-id
  u500000   ;; amount-source
  u500000   ;; amount-target
  u1000)    ;; min-nexus
```

### Transmitting Tokens
```clarity
(contract-call? .nexusswap transmit-source-to-target
  u0        ;; circuit-id
  u10000    ;; amount-in
  u9500)    ;; min-out
```

### Depleting a Circuit
```clarity
(contract-call? .nexusswap deplete-circuit
  u0       ;; circuit-id
  u5000    ;; nexus-burned
  u4900    ;; min-source
  u4900)   ;; min-target
```

## Security Considerations

- Always use minimum output parameters to guard against slippage
- Verify circuit data before executing large trades
- Large swaps may experience significant price impact
- Liquidity providers may be exposed to impermanent loss

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Security**: Bitcoin-anchored
- **Fee**: 0.3% per swap to liquidity providers
- **Pricing Model**: Constant product (x*y=k)
- **LP Token**: NEXUS

## Development

### Prerequisites
- Clarinet CLI
- Stacks wallet
- Node.js (for testing)

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```