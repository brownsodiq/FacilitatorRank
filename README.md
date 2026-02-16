# FacilitatorRank

A decentralized reputation system for knowledge facilitators built on the Stacks blockchain. FacilitatorRank tracks course completion rates, learner outcomes, and provides knowledge verification through immutable assessment oracles.

## Overview

FacilitatorRank creates a transparent, verifiable record of educational facilitator performance by tracking key metrics including course completions, learner outcomes, and assessment results. The system uses authorized assessment oracles to provide tamper-proof verification of learner achievements while calculating dynamic reputation scores for facilitators.

## Features

- **Facilitator Registration**: Educators can register as facilitators with an initial reputation score of 100
- **Course Management**: Facilitators can create and manage educational courses
- **Learner Enrollment**: Track learner participation across multiple courses
- **Immutable Assessment Records**: Oracle-verified assessment results stored permanently on-chain
- **Dynamic Reputation System**: Automatic reputation calculation based on completion rates and average scores
- **Oracle Authorization**: Contract owner controls which entities can verify assessments
- **Completion Rate Tracking**: Real-time metrics for individual courses and facilitators
- **Configurable Passing Threshold**: Adjustable minimum score requirement (default: 70%)

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 3
- **Contract Version**: 1.0.0
- **Default Oracle Threshold**: 70 (out of 100)
- **Reputation Weighting**: 60% completion rate, 40% average score

## Architecture

### Data Structures

#### Facilitators
Tracks educator reputation and performance metrics:
- Total courses created
- Total learners enrolled
- Total successful completions
- Average learner scores
- Dynamic reputation score
- Active status
- Registration timestamp

#### Courses
Stores course information and statistics:
- Facilitator (creator)
- Course title
- Learner count
- Completion count
- Average outcome score
- Creation timestamp
- Active status

#### Enrollments
Records learner participation:
- Enrollment timestamp
- Completion status
- Completion date
- Outcome score

#### Assessment Oracles
Authorized entities for verification:
- Authorization status
- Total assessments completed
- Registration timestamp

#### Assessments
Immutable verification records:
- Course ID
- Learner address
- Oracle address
- Score (0-100)
- Verification timestamp
- Metadata hash (for external data reference)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher (for testing)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd FacilitatorRank
```

2. Install dependencies:
```bash
cd FacilitatorRank_contract
npm install
```

3. Verify installation:
```bash
clarinet --version
```

4. Run the contract checks:
```bash
clarinet check
```

## Usage Examples

### Register as a Facilitator

```clarity
(contract-call? .FacilitatorRank register-facilitator)
```

### Create a Course

```clarity
(contract-call? .FacilitatorRank create-course "Introduction to Blockchain")
```

### Enroll a Learner

```clarity
(contract-call? .FacilitatorRank enroll-learner u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Register an Assessment Oracle (Owner Only)

```clarity
(contract-call? .FacilitatorRank register-oracle 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)
```

### Record Assessment Result (Oracle Only)

```clarity
(contract-call? .FacilitatorRank record-assessment
  u1
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u85
  "QmX7Z8K9...")
```

### Query Facilitator Information

```clarity
(contract-call? .FacilitatorRank get-facilitator 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Get Course Completion Rate

```clarity
(contract-call? .FacilitatorRank get-completion-rate u1)
```

### Get Facilitator Metrics

```clarity
(contract-call? .FacilitatorRank get-facilitator-metrics 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Contract Functions Documentation

### Public Functions

#### `register-facilitator`
Registers the caller as a new facilitator.

- **Parameters**: None
- **Returns**: `(response bool uint)` - Success or error code
- **Errors**:
  - `err-already-exists (u103)`: Facilitator already registered

#### `create-course (title (string-ascii 100))`
Creates a new course under the caller's facilitator account.

- **Parameters**:
  - `title`: Course title (max 100 characters)
- **Returns**: `(response uint uint)` - Course ID or error code
- **Authorization**: Must be registered, active facilitator
- **Errors**:
  - `err-facilitator-not-found (u107)`: Caller not registered as facilitator
  - `err-unauthorized (u102)`: Facilitator not active

#### `enroll-learner (course-id uint) (learner principal)`
Enrolls a learner in a specific course.

- **Parameters**:
  - `course-id`: Target course ID
  - `learner`: Learner's principal address
- **Returns**: `(response bool uint)` - Success or error code
- **Authorization**: Must be course facilitator
- **Errors**:
  - `err-course-not-found (u106)`: Invalid course ID
  - `err-unauthorized (u102)`: Caller not course facilitator or course inactive
  - `err-already-exists (u103)`: Learner already enrolled

#### `register-oracle (oracle principal)`
Registers an authorized assessment oracle.

- **Parameters**:
  - `oracle`: Principal address of oracle
- **Returns**: `(response bool uint)` - Success or error code
- **Authorization**: Contract owner only
- **Errors**:
  - `err-owner-only (u100)`: Caller not contract owner

#### `record-assessment (course-id uint) (learner principal) (score uint) (metadata-hash (string-ascii 64))`
Records an immutable assessment result and updates all related metrics.

- **Parameters**:
  - `course-id`: Course ID
  - `learner`: Learner principal
  - `score`: Assessment score (0-100)
  - `metadata-hash`: Reference hash for external assessment data
- **Returns**: `(response uint uint)` - Assessment ID or error code
- **Authorization**: Authorized oracle only
- **Errors**:
  - `err-invalid-oracle (u104)`: Caller not authorized oracle
  - `err-course-not-found (u106)`: Invalid course ID
  - `err-not-found (u101)`: Learner not enrolled
  - `err-invalid-score (u105)`: Score exceeds 100

**Side Effects**:
- Updates enrollment completion status
- Updates course completion count and average outcome
- Recalculates facilitator reputation score
- Increments oracle assessment count

#### `deactivate-course (course-id uint)`
Deactivates a course, preventing new enrollments.

- **Parameters**:
  - `course-id`: Course to deactivate
- **Returns**: `(response bool uint)` - Success or error code
- **Authorization**: Course facilitator only
- **Errors**:
  - `err-course-not-found (u106)`: Invalid course ID
  - `err-unauthorized (u102)`: Caller not course facilitator

#### `set-oracle-threshold (new-threshold uint)`
Updates the minimum passing score threshold.

- **Parameters**:
  - `new-threshold`: New threshold value (0-100)
- **Returns**: `(response bool uint)` - Success or error code
- **Authorization**: Contract owner only
- **Errors**:
  - `err-owner-only (u100)`: Caller not contract owner
  - `err-invalid-score (u105)`: Threshold exceeds 100

#### `revoke-oracle (oracle principal)`
Revokes oracle authorization.

- **Parameters**:
  - `oracle`: Oracle to revoke
- **Returns**: `(response bool uint)` - Success or error code
- **Authorization**: Contract owner only
- **Errors**:
  - `err-owner-only (u100)`: Caller not contract owner
  - `err-not-found (u101)`: Oracle not registered

### Read-Only Functions

#### `get-facilitator (facilitator principal)`
Retrieves complete facilitator information.

- **Returns**: `(response (optional {...}) uint)`

#### `get-course (course-id uint)`
Retrieves course details.

- **Returns**: `(response (optional {...}) uint)`

#### `get-enrollment (course-id uint) (learner principal)`
Retrieves enrollment information.

- **Returns**: `(response (optional {...}) uint)`

#### `get-assessment (assessment-id uint)`
Retrieves immutable assessment record.

- **Returns**: `(response (optional {...}) uint)`

#### `get-oracle (oracle principal)`
Retrieves oracle information.

- **Returns**: `(response (optional {...}) uint)`

#### `get-completion-rate (course-id uint)`
Calculates course completion rate.

- **Returns**: `(response {learners: uint, completions: uint, rate: uint} uint)`
- **Note**: Rate is percentage (0-100)

#### `get-facilitator-metrics (facilitator principal)`
Retrieves comprehensive facilitator performance metrics.

- **Returns**: `(response {courses: uint, learners: uint, completions: uint, completion-rate: uint, average-score: uint, reputation: uint} uint)`

#### `get-oracle-threshold`
Returns current passing threshold.

- **Returns**: `(response uint uint)`

## Deployment Guide

### Local Development (Devnet)

1. Start the local Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
::deploy_contract contracts/FacilitatorRank.clar
```

3. Test contract functions interactively within the console.

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Verify deployment:
```bash
clarinet deployments get-status testnet
```

### Mainnet Deployment

1. Review and update `settings/Mainnet.toml`

2. Create a mainnet deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Deploy to mainnet:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

**WARNING**: Ensure thorough testing on testnet before mainnet deployment. Once deployed, the contract owner will be permanently set.

## Reputation Calculation

The reputation score is calculated using a weighted formula:

```
reputation = (completion_rate * 0.60) + (average_score * 0.40)
```

Where:
- **completion_rate**: Percentage of enrolled learners who passed (0-100)
- **average_score**: Mean score of all passing assessments (0-100)

This creates a balanced metric that rewards both successful completion rates and high-quality outcomes.

## Security Considerations

### Access Control

- **Contract Owner**: Has exclusive rights to register/revoke oracles and set thresholds
- **Facilitators**: Can only manage their own courses and enrollments
- **Oracles**: Can only record assessments, cannot modify other data
- **Learners**: No direct contract interaction (managed by facilitators)

### Immutability

- Assessment records are permanently stored and cannot be modified
- Historical data remains intact even if oracles are revoked
- Course deactivation does not delete historical enrollment data

### Best Practices

1. **Oracle Selection**: Only authorize trusted, verified assessment providers
2. **Threshold Management**: Changes to oracle threshold do not retroactively affect existing assessments
3. **Metadata Hashing**: Store detailed assessment data off-chain and reference via hash
4. **Regular Monitoring**: Track oracle performance and revoke if necessary
5. **Course Lifecycle**: Deactivate courses when no longer accepting enrollments
6. **Principal Verification**: Verify learner principals before enrollment to prevent errors

### Known Limitations

- No mechanism to dispute or appeal assessment results
- Reputation scores cannot be manually adjusted
- No course capacity limits (manage off-chain)
- No time-based enrollment windows (manage via course activation)
- Assessment records consume storage permanently

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation restricted to contract owner |
| u101 | err-not-found | Requested entity does not exist |
| u102 | err-unauthorized | Caller lacks required authorization |
| u103 | err-already-exists | Entity already exists (duplicate registration) |
| u104 | err-invalid-oracle | Oracle not authorized |
| u105 | err-invalid-score | Score value exceeds maximum (100) |
| u106 | err-course-not-found | Course ID does not exist |
| u107 | err-facilitator-not-found | Facilitator not registered |
| u108 | err-assessment-failed | Assessment processing failed |

## Testing

Run the contract checks:
```bash
clarinet check
```

Execute unit tests (if available):
```bash
clarinet test
```

Integration testing:
```bash
clarinet integrate
```

## Contributing

Contributions are welcome. Please ensure:

1. All changes pass `clarinet check` without errors
2. New features include appropriate documentation
3. Security implications are clearly documented
4. Code follows existing style conventions

## License

This project is provided as-is for educational and development purposes. Review and modify according to your specific requirements before production deployment.

## Support

For issues, questions, or contributions, please open an issue in the project repository.

## Changelog

### Version 1.0.0
- Initial release
- Facilitator registration and reputation tracking
- Course creation and management
- Learner enrollment system
- Assessment oracle integration
- Immutable assessment records
- Dynamic reputation calculation
- Completion rate metrics
