# OracleScore

A comprehensive data oracle reputation system built on the Stacks blockchain for measuring and tracking oracle feed accuracy, uptime performance, and dispute resolution history with cryptographic proof verification and penalty escrows.

## Overview

OracleScore provides a decentralized reputation management system for data oracles, ensuring data integrity and accountability through transparent performance metrics, cryptographic proofs, and economic incentives via staked escrows.

## Features

- **Oracle Registration**: Register as a data oracle with minimum stake requirements (1000 STX)
- **Performance Tracking**: Comprehensive metrics for feed accuracy and uptime monitoring
- **Cryptographic Verification**: Data feeds include cryptographic proof hashes for verification
- **Dispute Resolution**: Challenge inaccurate feeds with evidence-based dispute mechanism
- **Reputation Scoring**: Automatic calculation of reputation scores based on multiple performance factors
- **Penalty Escrows**: Locked stake amounts for oracles with disputed or inaccurate feeds
- **Quality Thresholds**: Configurable accuracy (95%) and uptime (98%) benchmarks
- **Transparent Metrics**: Public read-only functions for querying oracle statistics

## Technical Specifications

### Blockchain Platform
- **Network**: Stacks Blockchain
- **Language**: Clarity
- **Version**: 1.0.0
- **Clarity Version**: 3

### Key Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| Minimum Stake | 1000 STX | Required initial stake for oracle registration |
| Accuracy Threshold | 95% | Minimum accuracy rate for quality certification |
| Uptime Threshold | 98% | Minimum uptime rate for quality certification |
| Initial Reputation | 100% | Starting reputation score for new oracles |

### Reputation Scoring System

The reputation score is calculated on a scale of 0-10000 (representing 0-100%) with weighted components:

- **Accuracy Score**: 50% weight (0-5000 points) - Based on verified vs total feeds
- **Uptime Score**: 30% weight (0-3000 points) - Based on successful uptime checks
- **Dispute Score**: 20% weight (0-2000 points) - Based on disputes won vs total disputes

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0 or higher
- [Stacks CLI](https://docs.stacks.co/docs/command-line-interface) (optional)
- Node.js v16+ (for testing)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd OracleScore
```

2. Navigate to the contract directory:
```bash
cd OracleScore_contract
```

3. Verify the contract:
```bash
clarinet check
```

4. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Register as an Oracle

```clarity
(contract-call? .OracleScore register-oracle
    "MyOracle"                           ;; oracle name
    0x1234...                            ;; endpoint hash (32 bytes)
    (list "BTC-USD" "ETH-USD" "STX-USD") ;; supported feeds
    u1000000000                          ;; stake amount (1000 STX)
)
```

### Submit a Data Feed

```clarity
(contract-call? .OracleScore submit-feed
    u1                  ;; feed-id
    0xabcd...           ;; data-hash (32 bytes)
    0xef12...           ;; proof-hash (32 bytes)
)
```

### Verify a Feed

```clarity
(contract-call? .OracleScore verify-feed
    'SP2...ORACLE       ;; oracle principal
    u1                  ;; feed-id
    true                ;; is-accurate
)
```

### Create a Dispute

```clarity
(contract-call? .OracleScore create-dispute
    'SP2...ORACLE                       ;; oracle principal
    u1                                  ;; feed-id
    "Incorrect price data"              ;; reason
    0x5678...                           ;; evidence-hash
)
```

### Query Oracle Information

```clarity
;; Get full oracle data
(contract-call? .OracleScore get-oracle 'SP2...ORACLE)

;; Get reputation score
(contract-call? .OracleScore get-reputation-score 'SP2...ORACLE)

;; Check quality thresholds
(contract-call? .OracleScore check-oracle-quality 'SP2...ORACLE)

;; Get accuracy percentage
(contract-call? .OracleScore get-accuracy-percentage 'SP2...ORACLE)

;; Get uptime percentage
(contract-call? .OracleScore get-uptime-percentage 'SP2...ORACLE)
```

## Contract Functions Documentation

### Public Functions

#### Oracle Management

**`register-oracle`**
- Registers a new oracle with initial stake
- Parameters: `name`, `endpoint-hash`, `supported-feeds`, `stake-amount`
- Minimum stake: 1000 STX
- Returns: `(ok true)` on success

**`add-stake`**
- Adds additional stake to an existing oracle's escrow
- Parameters: `amount`
- Caller must be registered oracle
- Returns: `(ok true)` on success

**`withdraw-stake`**
- Withdraws available stake (not locked in penalties)
- Parameters: `amount`
- Must maintain minimum stake threshold
- Returns: `(ok true)` on success

**`deactivate-oracle`**
- Deactivates an oracle (requires zero locked amount)
- No parameters
- Returns: `(ok true)` on success

#### Data Feed Operations

**`submit-feed`**
- Submits a new data feed with cryptographic proofs
- Parameters: `feed-id`, `data-hash`, `proof-hash`
- Oracle must be active
- Returns: `(ok feed-id)` on success

**`verify-feed`**
- Verifies the accuracy of a submitted feed
- Parameters: `oracle`, `feed-id`, `is-accurate`
- Only callable by contract owner or oracle
- Updates oracle accuracy metrics and reputation
- Returns: `(ok true)` on success

#### Uptime Monitoring

**`record-uptime-check`**
- Records an uptime check for an oracle
- Parameters: `oracle`, `check-id`, `response-received`, `response-time`
- Only callable by contract owner
- Updates oracle uptime metrics and reputation
- Returns: `(ok true)` on success

#### Dispute Resolution

**`create-dispute`**
- Initiates a dispute against a data feed
- Parameters: `oracle`, `feed-id`, `reason`, `evidence-hash`
- Feed must not already be disputed
- Returns: `(ok dispute-id)` on success

**`resolve-dispute`**
- Resolves a pending dispute
- Parameters: `dispute-id`, `oracle-won`, `penalty-amount`
- Only callable by contract owner
- Applies penalties if oracle lost
- Returns: `(ok true)` on success

### Read-Only Functions

**`get-oracle`**
- Retrieves complete oracle information
- Parameters: `oracle` (principal)
- Returns: Oracle data including all metrics

**`get-oracle-metadata`**
- Retrieves oracle metadata
- Parameters: `oracle` (principal)
- Returns: Name, endpoint hash, and supported feeds

**`get-oracle-escrow`**
- Retrieves oracle escrow information
- Parameters: `oracle` (principal)
- Returns: Locked amount, available amount, last update height

**`get-feed`**
- Retrieves data feed information
- Parameters: `oracle`, `feed-id`
- Returns: Feed data including hashes, verification status

**`get-dispute`**
- Retrieves dispute information
- Parameters: `dispute-id`
- Returns: Complete dispute details and resolution

**`get-uptime-check`**
- Retrieves uptime check record
- Parameters: `oracle`, `check-id`
- Returns: Check details and response information

**`get-reputation-score`**
- Gets the current reputation score
- Parameters: `oracle` (principal)
- Returns: Reputation score (0-10000)

**`check-oracle-quality`**
- Checks if oracle meets quality thresholds
- Parameters: `oracle` (principal)
- Returns: Accuracy/uptime rates and threshold compliance

**`get-contract-stats`**
- Retrieves overall contract statistics
- No parameters
- Returns: Total oracles, feeds, disputes, penalty pool

**`get-accuracy-percentage`**
- Calculates oracle accuracy percentage
- Parameters: `oracle` (principal)
- Returns: Accuracy rate (0-10000 = 0-100%)

**`get-uptime-percentage`**
- Calculates oracle uptime percentage
- Parameters: `oracle` (principal)
- Returns: Uptime rate (0-10000 = 0-100%)

## Deployment Guide

### Local Development (Clarinet)

1. Start the Clarinet console:
```bash
clarinet console
```

2. Deploy the contract in the console:
```clarity
(contract-call? .OracleScore register-oracle ...)
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments apply -p testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Review and test thoroughly on testnet first

3. Deploy to mainnet:
```bash
clarinet deployments apply -p mainnet
```

4. Verify contract deployment on [Stacks Explorer](https://explorer.stacks.co/)

## Security Notes

### Access Control

- **Contract Owner**: The deployer (`tx-sender` at deployment) has privileged access to:
  - Verify feeds
  - Record uptime checks
  - Resolve disputes

- **Oracle Operations**: Only registered oracles can:
  - Submit feeds
  - Add/withdraw stake (their own)
  - Deactivate themselves

- **Public Operations**: Anyone can:
  - Create disputes (with evidence)
  - Query oracle information
  - View reputation scores

### Economic Security

- **Minimum Stake**: 1000 STX required prevents Sybil attacks and ensures economic commitment
- **Penalty Escrows**: Locked stakes for disputed oracles create economic disincentives for malicious behavior
- **Dispute Mechanism**: Evidence-based disputes with penalty amounts ensure accountability

### Best Practices

1. **Oracle Operators**:
   - Maintain sufficient stake above minimum requirements
   - Monitor escrow balance regularly
   - Ensure endpoint availability for uptime checks
   - Include valid cryptographic proofs with all feeds

2. **Contract Users**:
   - Verify oracle reputation scores before relying on data
   - Check quality thresholds (accuracy/uptime rates)
   - Review dispute history
   - Monitor feed verification status

3. **Administrators**:
   - Implement proper authorization for feed verification in production
   - Establish clear dispute resolution procedures
   - Monitor penalty pool and overall system health
   - Consider implementing timelocks for sensitive operations

### Known Limitations

- Authorization for feed verification is basic (owner or oracle only)
- No automatic slashing mechanism (requires manual dispute resolution)
- Penalty amounts are set during dispute resolution (not predetermined)
- No reward distribution mechanism for challengers who win disputes
- Uptime checks must be triggered externally (not autonomous)

### Audit Recommendations

Before production deployment:
- Complete formal security audit
- Implement comprehensive test coverage
- Add automated slashing conditions
- Enhance authorization with role-based access control
- Consider oracle rotation/delegation mechanisms
- Add emergency pause functionality

## Data Structures

### Oracle Record
```clarity
{
    is-active: bool,
    stake-amount: uint,
    registration-height: uint,
    total-feeds: uint,
    accurate-feeds: uint,
    total-uptime-checks: uint,
    successful-uptime: uint,
    disputes-won: uint,
    disputes-lost: uint,
    total-penalties: uint,
    reputation-score: uint
}
```

### Escrow Record
```clarity
{
    locked-amount: uint,
    available-amount: uint,
    last-update-height: uint
}
```

### Feed Record
```clarity
{
    data-hash: (buff 32),
    proof-hash: (buff 32),
    timestamp: uint,
    block-height: uint,
    is-verified: bool,
    is-disputed: bool
}
```

### Dispute Record
```clarity
{
    feed-oracle: principal,
    feed-id: uint,
    challenger: principal,
    dispute-reason: (string-ascii 256),
    evidence-hash: (buff 32),
    resolution: (optional bool),
    resolution-height: (optional uint),
    penalty-amount: uint
}
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Operation requires contract owner privileges |
| u101 | `err-not-found` | Oracle or resource not found |
| u102 | `err-already-exists` | Oracle already registered |
| u103 | `err-invalid-proof` | Invalid cryptographic proof |
| u104 | `err-insufficient-stake` | Stake amount below minimum requirement |
| u105 | `err-oracle-inactive` | Oracle is not active |
| u106 | `err-invalid-params` | Invalid parameters provided |
| u107 | `err-escrow-locked` | Escrow has locked funds (cannot deactivate) |
| u108 | `err-unauthorized` | Caller lacks authorization |

## Contributing

Contributions are welcome. Please ensure:
- All tests pass
- Code follows Clarity best practices
- Security implications are considered
- Documentation is updated

## License

This project license should be specified by the repository owner.

## Support

For issues, questions, or contributions, please refer to the project repository issue tracker.
