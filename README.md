# SafeguardIndex

A distributed oracle network for scoring digital asset protection providers, assigning high-security reputation tokens based on cryptographic proofs on the Stacks blockchain.

## Overview

SafeguardIndex is a decentralized reputation system that enables oracles to assess and score digital asset protection providers through cryptographic proof verification. The smart contract implements a consensus-based scoring mechanism where multiple oracles submit assessments, and provider reputations are finalized through collective agreement. High-performing providers earn Security Reputation Tokens (SRT) that serve as verifiable proof of their security standing.

## Features

- **Decentralized Oracle Network**: Stake-based oracle registration system with minimum collateral requirements
- **Provider Reputation Scoring**: Transparent scoring mechanism with values ranging from 0 to 10000 (two decimal precision)
- **Cryptographic Proof Verification**: Oracles submit assessments with proof hashes for accountability
- **Consensus-Based Finalization**: Scores are finalized only when minimum oracle threshold is reached
- **Security Reputation Tokens (SRT)**: Fungible tokens minted to providers based on their reputation scores
- **Stake-Weighted Assessments**: Oracle stakes influence the weight of their submissions
- **Oracle Reputation Management**: Track oracle performance and suspend malicious actors
- **Real-Time Network Statistics**: Query total oracles, providers, and assessments

## Technical Specifications

### Blockchain Platform
- **Network**: Stacks Blockchain
- **Language**: Clarity
- **Clarity Version**: 3
- **Contract Version**: 1.0.0

### Key Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| `min-oracle-stake` | 1,000,000 STX | Minimum stake required for oracle registration |
| `max-score` | 10,000 | Maximum reputation score (100.00 with 2 decimals) |
| `min-consensus-threshold` | 3 | Minimum oracles needed to finalize a score |

### Data Structures

**Oracle Registry**
- Stake amount
- Reputation score
- Total assessments submitted
- Active status
- Registration block height

**Provider Registry**
- Provider name (max 50 characters)
- Reputation score
- Total assessments received
- Reputation tokens balance
- Registration and last update timestamps

**Assessment Records**
- Score value
- Cryptographic proof hash (32 bytes)
- Timestamp
- Stake weight

**Consensus Tracking**
- Aggregate score total
- Contributing oracle count
- Finalization status

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or higher
- [Node.js](https://nodejs.org/) v18 or higher
- [npm](https://www.npmjs.com/) v9 or higher

### Setup

1. Clone the repository:
```bash
git clone https://github.com/yourusername/SafeguardIndex.git
cd SafeguardIndex
```

2. Navigate to the contract directory:
```bash
cd SafeguardIndex_contract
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

### Oracle Registration

Register as an oracle by staking the minimum required STX:

```clarity
;; Register with 1,500,000 microSTX stake
(contract-call? .SafeguardIndex register-oracle u1500000)
```

### Provider Registration

Protection providers can register to receive reputation assessments:

```clarity
;; Register as a provider
(contract-call? .SafeguardIndex register-provider "SecureVault Pro")
```

### Submit Assessment

Oracles submit assessments with cryptographic proof:

```clarity
;; Submit assessment for a provider
;; Score: 8500 (85.00), Proof: 32-byte hash
(contract-call? .SafeguardIndex submit-assessment
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    u8500
    0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef)
```

### Query Provider Score

Check a provider's current reputation score:

```clarity
;; Get provider reputation score
(contract-call? .SafeguardIndex get-provider-score
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Check Oracle Status

Verify if an address is an active oracle:

```clarity
;; Check oracle status
(contract-call? .SafeguardIndex is-active-oracle
    'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE)
```

### View Network Statistics

Get overall network statistics:

```clarity
;; Returns oracle count, provider count, and total assessments
(contract-call? .SafeguardIndex get-network-stats)
```

## Contract Functions Documentation

### Public Functions

#### `register-oracle`
```clarity
(define-public (register-oracle (stake-amount uint)))
```
Registers the caller as an oracle node in the network.
- **Parameters**: `stake-amount` - Amount of STX to stake (must meet minimum requirement)
- **Returns**: `(ok true)` on success
- **Errors**: `err-insufficient-stake`, `err-already-registered`

#### `register-provider`
```clarity
(define-public (register-provider (provider-name (string-ascii 50))))
```
Registers the caller as a protection provider.
- **Parameters**: `provider-name` - Name of the protection service (max 50 ASCII characters)
- **Returns**: `(ok true)` on success
- **Errors**: `err-already-registered`

#### `submit-assessment`
```clarity
(define-public (submit-assessment (provider principal) (score uint) (proof-hash (buff 32))))
```
Submits a security assessment for a provider with cryptographic proof.
- **Parameters**:
  - `provider` - Principal address of the provider being assessed
  - `score` - Reputation score (0-10000)
  - `proof-hash` - 32-byte cryptographic proof hash
- **Returns**: `(ok true)` on success
- **Errors**: `err-not-oracle`, `err-oracle-suspended`, `err-invalid-score`, `err-provider-not-found`
- **Note**: Automatically finalizes score when consensus threshold is reached

#### `withdraw-oracle-stake`
```clarity
(define-public (withdraw-oracle-stake))
```
Allows an oracle to withdraw their stake and deactivate.
- **Parameters**: None
- **Returns**: `(ok stake-amount)` with the withdrawn amount
- **Errors**: `err-not-oracle`, `err-oracle-suspended`

#### `suspend-oracle`
```clarity
(define-public (suspend-oracle (oracle principal)))
```
Owner-only function to suspend a malicious oracle.
- **Parameters**: `oracle` - Principal address of the oracle to suspend
- **Returns**: `(ok true)` on success
- **Errors**: `err-owner-only`, `err-not-oracle`

### Read-Only Functions

#### `get-oracle-info`
```clarity
(define-read-only (get-oracle-info (oracle principal)))
```
Retrieves complete information about an oracle.
- **Returns**: Optional oracle data including stake, reputation, and status

#### `get-provider-info`
```clarity
(define-read-only (get-provider-info (provider principal)))
```
Retrieves complete information about a provider.
- **Returns**: Optional provider data including name, scores, and timestamps

#### `get-provider-score`
```clarity
(define-read-only (get-provider-score (provider principal)))
```
Gets the current reputation score for a provider.
- **Returns**: `(ok uint)` with the reputation score

#### `get-provider-tokens`
```clarity
(define-read-only (get-provider-tokens (provider principal)))
```
Gets the Security Reputation Token balance for a provider.
- **Returns**: `(ok uint)` with the token balance

#### `get-assessment`
```clarity
(define-read-only (get-assessment (oracle principal) (provider principal) (assessment-id uint)))
```
Retrieves a specific assessment record.
- **Returns**: Optional assessment data

#### `get-consensus-data`
```clarity
(define-read-only (get-consensus-data (provider principal)))
```
Gets the current consensus round data for a provider.
- **Returns**: Optional consensus data including aggregate scores and oracle count

#### `get-network-stats`
```clarity
(define-read-only (get-network-stats))
```
Retrieves overall network statistics.
- **Returns**: `(ok {oracle-count, provider-count, total-assessments})`

#### `is-active-oracle`
```clarity
(define-read-only (is-active-oracle (oracle principal)))
```
Checks if an address is an active oracle.
- **Returns**: `(ok bool)` indicating active status

## Deployment Guide

### Local Development (Devnet)

1. Start the local Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```bash
clarinet integrate
```

3. The contract will be available at: `.SafeguardIndex`

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

5. Verify and monitor the deployment:
```bash
clarinet deployments check --mainnet
```

## Security Considerations

### Oracle Security
- **Stake Requirements**: Oracles must stake a significant amount of STX to participate, creating economic incentive for honest behavior
- **Suspension Mechanism**: Contract owner can suspend malicious oracles to protect network integrity
- **Reputation Tracking**: Oracle performance is tracked for accountability

### Assessment Integrity
- **Cryptographic Proofs**: All assessments require proof hashes for verifiability
- **Consensus Requirement**: Scores are finalized only after minimum oracle threshold is reached
- **Stake Weighting**: Higher-staked oracles contribute more weight to assessments

### Access Control
- **Owner-Only Functions**: Critical administrative functions are restricted to contract owner
- **Oracle Validation**: Assessment submissions require active oracle status
- **Provider Registration**: Only registered providers can receive assessments

### Best Practices
1. **Oracle Selection**: Carefully vet oracles before allowing them into the network
2. **Proof Verification**: Implement off-chain verification of proof hashes
3. **Stake Monitoring**: Monitor oracle stakes to ensure adequate collateral
4. **Regular Audits**: Review assessment patterns for anomalies
5. **Consensus Tuning**: Adjust consensus threshold based on network size and requirements

## Testing

Run the full test suite:
```bash
npm test
```

Run tests with coverage report:
```bash
npm run test:report
```

Watch mode for development:
```bash
npm run test:watch
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Function can only be called by contract owner |
| u101 | `err-not-oracle` | Caller is not a registered oracle |
| u102 | `err-already-registered` | Address is already registered |
| u103 | `err-not-registered` | Address is not registered |
| u104 | `err-invalid-score` | Score exceeds maximum allowed value |
| u105 | `err-insufficient-stake` | Stake amount below minimum requirement |
| u106 | `err-provider-not-found` | Provider does not exist in registry |
| u107 | `err-invalid-proof` | Cryptographic proof validation failed |
| u108 | `err-oracle-suspended` | Oracle has been suspended |

## Architecture

### Consensus Mechanism

SafeguardIndex implements a round-based consensus system:

1. **Assessment Submission**: Oracles submit scores with proof hashes
2. **Aggregation**: Scores are aggregated in the current consensus round
3. **Threshold Check**: System checks if minimum oracle count is reached
4. **Finalization**: Once threshold is met, average score is calculated
5. **Token Minting**: Security Reputation Tokens are minted based on final score
6. **Round Advancement**: New consensus round begins for future assessments

### Token Economics

- Security Reputation Tokens (SRT) are minted based on finalized scores
- Conversion rate: `tokens = score / 100`
- Example: Score of 8500 (85.00) results in 85 SRT tokens
- Tokens are non-transferable reputation indicators

## License

This project is licensed under the ISC License.

## Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## Support

For issues, questions, or contributions, please open an issue in the GitHub repository.

## Acknowledgments

Built with Clarity on the Stacks blockchain, leveraging Clarinet for development and testing.
