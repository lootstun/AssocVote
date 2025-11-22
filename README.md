# AssocVote

On-chain voting system for residential association bylaws and community decisions featuring weighted voting and escrow-locked execution of approved changes.

## Overview

AssocVote is a Clarity smart contract built on the Stacks blockchain that enables residential associations to conduct transparent, immutable voting on community decisions. The contract implements weighted voting based on property ownership or membership status, with built-in safeguards including quorum requirements, approval thresholds, and time-locked execution periods.

## Features

- **Weighted Voting System**: Each member has a voting weight that can represent property size, ownership percentage, or other configurable metrics
- **Flexible Proposal Types**: Support for various proposal categories (bylaws, budget, maintenance, etc.)
- **Quorum Requirements**: Automatic validation that sufficient voting weight participates (50% threshold)
- **Supermajority Approval**: Proposals require 60% approval from participating voters to pass
- **Time-Locked Voting Periods**: Standard 7-day voting window (~1008 blocks at 10 minutes per block)
- **Escrow Lock Period**: 48-hour delay (~288 blocks) between approval and execution for community review
- **Member Management**: Owner-controlled member registry with activation/deactivation capabilities
- **Vote Tracking**: Immutable record of all votes cast with prevention of double voting
- **Transparent Results**: Public read-only functions for checking proposal status and results

## Technical Specifications

### Blockchain Platform
- **Network**: Stacks Blockchain
- **Language**: Clarity
- **Version**: 1.0.0

### Governance Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| Quorum Percentage | 50% | Minimum voting weight required for valid proposal |
| Pass Threshold | 60% | Minimum approval percentage needed to pass |
| Voting Period | 1008 blocks | Approximately 7 days |
| Escrow Period | 288 blocks | Approximately 48 hours |

### Data Structures

#### Members Map
```clarity
{
    weight: uint,      // Voting weight assigned to member
    active: bool       // Membership status
}
```

#### Proposals Map
```clarity
{
    proposer: principal,
    title: (string-ascii 100),
    description: (string-utf8 500),
    proposal-type: (string-ascii 20),
    start-block: uint,
    end-block: uint,
    votes-for: uint,
    votes-against: uint,
    total-votes: uint,
    executed: bool,
    approved: bool,
    approval-block: (optional uint)
}
```

#### Votes Map
```clarity
{
    vote: bool,        // true = for, false = against
    weight: uint       // Weight of voter at time of vote
}
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action restricted to contract owner |
| u101 | err-not-member | Caller is not an active member |
| u102 | err-already-voted | Member has already voted on this proposal |
| u103 | err-proposal-not-found | Proposal ID does not exist |
| u104 | err-voting-closed | Voting period has ended or not started |
| u105 | err-voting-active | Voting period still in progress |
| u106 | err-proposal-not-passed | Proposal did not meet approval criteria |
| u107 | err-already-executed | Proposal has already been executed |
| u108 | err-execution-locked | Escrow period has not elapsed |
| u109 | err-insufficient-quorum | Not enough votes to meet quorum |
| u110 | err-invalid-weight | Voting weight must be greater than zero |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) v18 or higher (for testing)
- [Stacks Wallet](https://www.hiro.so/wallet) (for mainnet/testnet deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd AssocVote
```

2. Install dependencies:
```bash
cd AssocVote_contract
npm install
```

3. Verify installation:
```bash
clarinet --version
```

### Running Tests

Run the test suite with coverage and cost analysis:

```bash
npm test                    # Run tests once
npm run test:report        # Run with coverage and cost reports
npm run test:watch         # Watch mode for development
```

## Usage Examples

### Member Management (Owner Only)

#### Add a Member
```clarity
(contract-call? .AssocVote add-member 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u100)
;; Adds member with voting weight of 100
```

#### Remove a Member
```clarity
(contract-call? .AssocVote remove-member 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Deactivates the member
```

### Creating Proposals

Any active member can create a proposal:

```clarity
(contract-call? .AssocVote create-proposal
    "Increase HOA Fees"
    "Proposal to increase monthly HOA fees by 10% to fund pool renovation"
    "budget"
)
;; Returns: (ok u1) - proposal ID
```

### Voting on Proposals

Active members can cast weighted votes:

```clarity
;; Vote in favor
(contract-call? .AssocVote cast-vote u1 true)

;; Vote against
(contract-call? .AssocVote cast-vote u1 false)
```

### Finalizing Proposals

After the voting period ends, anyone can finalize:

```clarity
(contract-call? .AssocVote finalize-proposal u1)
;; Returns: (ok true) if approved, (ok false) if rejected
```

### Executing Approved Proposals

After the escrow period, approved proposals can be executed:

```clarity
(contract-call? .AssocVote execute-proposal u1)
;; Returns: (ok true) on successful execution
```

### Query Functions

#### Check Member Status
```clarity
(contract-call? .AssocVote get-member 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (some {weight: u100, active: true})
```

#### Get Proposal Details
```clarity
(contract-call? .AssocVote get-proposal u1)
;; Returns full proposal data
```

#### Check Proposal Results
```clarity
(contract-call? .AssocVote get-proposal-results u1)
;; Returns: {votes-for, votes-against, total-votes, quorum-met, passed, executed}
```

#### Verify Member Status
```clarity
(contract-call? .AssocVote is-member 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: true or false
```

#### Check if Proposal is Active
```clarity
(contract-call? .AssocVote is-proposal-active-at-height u1 stacks-block-height)
;; Returns: true if voting is open
```

#### Check if Proposal Can Be Executed
```clarity
(contract-call? .AssocVote can-execute-proposal-at-height u1 stacks-block-height)
;; Returns: true if escrow period has passed
```

## Contract Functions Documentation

### Public Functions

#### add-member
**Access**: Owner only
**Parameters**:
- `member` (principal) - Address of the member to add
- `weight` (uint) - Voting weight to assign

**Description**: Adds a new member or updates an existing member's voting weight. Automatically adjusts the total voting weight.

**Returns**: `(ok true)` on success

**Errors**:
- `err-owner-only` - Caller is not contract owner
- `err-invalid-weight` - Weight must be greater than zero

---

#### remove-member
**Access**: Owner only
**Parameters**:
- `member` (principal) - Address of the member to remove

**Description**: Deactivates a member and adjusts total voting weight accordingly.

**Returns**: `(ok true)` on success

**Errors**:
- `err-owner-only` - Caller is not contract owner

---

#### create-proposal
**Access**: Active members only
**Parameters**:
- `title` (string-ascii 100) - Proposal title
- `description` (string-utf8 500) - Detailed description
- `proposal-type` (string-ascii 20) - Category (e.g., "bylaws", "budget", "maintenance")

**Description**: Creates a new proposal with automatic voting period calculation starting at current block height.

**Returns**: `(ok proposal-id)` - ID of newly created proposal

**Errors**:
- `err-not-member` - Caller is not an active member

---

#### cast-vote
**Access**: Active members only
**Parameters**:
- `proposal-id` (uint) - ID of the proposal
- `vote-for` (bool) - true for approval, false for rejection

**Description**: Records a weighted vote on an active proposal. Each member can vote only once per proposal.

**Returns**: `(ok true)` on success

**Errors**:
- `err-not-member` - Caller is not an active member
- `err-proposal-not-found` - Invalid proposal ID
- `err-voting-closed` - Voting period has ended or not started
- `err-already-voted` - Member has already voted on this proposal

---

#### finalize-proposal
**Access**: Public
**Parameters**:
- `proposal-id` (uint) - ID of the proposal to finalize

**Description**: Finalizes proposal after voting period ends, checking quorum and approval thresholds. Sets approval status and locks escrow period if passed.

**Returns**: `(ok true)` if approved, `(ok false)` if rejected

**Errors**:
- `err-proposal-not-found` - Invalid proposal ID
- `err-voting-active` - Voting period has not ended
- `err-already-executed` - Proposal already executed

---

#### execute-proposal
**Access**: Public
**Parameters**:
- `proposal-id` (uint) - ID of the proposal to execute

**Description**: Executes an approved proposal after the escrow lock period has elapsed. Marks proposal as executed to prevent duplicate execution.

**Returns**: `(ok true)` on success

**Errors**:
- `err-proposal-not-found` - Invalid proposal ID
- `err-proposal-not-passed` - Proposal was not approved
- `err-already-executed` - Proposal already executed
- `err-execution-locked` - Escrow period has not elapsed

---

### Read-Only Functions

#### get-member
**Parameters**: `member` (principal)
**Returns**: `(optional {weight: uint, active: bool})`

#### get-proposal
**Parameters**: `proposal-id` (uint)
**Returns**: `(optional {proposal data})`

#### get-vote
**Parameters**: `proposal-id` (uint), `voter` (principal)
**Returns**: `(optional {vote: bool, weight: uint})`

#### get-total-voting-weight
**Returns**: `(ok uint)` - Total voting weight of all active members

#### get-proposal-counter
**Returns**: `(ok uint)` - Current proposal counter

#### is-member
**Parameters**: `address` (principal)
**Returns**: `bool` - true if address is active member

#### is-proposal-active-at-height
**Parameters**: `proposal-id` (uint), `height` (uint)
**Returns**: `bool` - true if proposal is currently accepting votes

#### can-execute-proposal-at-height
**Parameters**: `proposal-id` (uint), `height` (uint)
**Returns**: `bool` - true if proposal can be executed

#### get-proposal-results
**Parameters**: `proposal-id` (uint)
**Returns**: `(ok {votes-for, votes-against, total-votes, quorum-met, passed, executed})`

## Deployment Guide

### Local Development (Clarinet)

1. Start Clarinet console:
```bash
cd AssocVote_contract
clarinet console
```

2. Deploy and test in REPL:
```clarity
::get_contracts_info
```

### Testnet Deployment

1. Configure your deployment settings in `Clarinet.toml`

2. Generate deployment plan:
```bash
clarinet deployment generate --testnet
```

3. Deploy to testnet:
```bash
clarinet deployment apply --testnet
```

### Mainnet Deployment

1. Review and audit the contract thoroughly

2. Generate mainnet deployment plan:
```bash
clarinet deployment generate --mainnet
```

3. Deploy to mainnet:
```bash
clarinet deployment apply --mainnet
```

4. Verify contract on explorer:
```
https://explorer.stacks.co/
```

### Post-Deployment Setup

After deployment, the contract owner should:

1. Add initial members with appropriate voting weights
2. Verify total voting weight calculation
3. Create a test proposal to validate functionality
4. Document the contract address for community reference

## Security Considerations

### Access Control
- Only the contract owner can add or remove members
- Member weight modifications require owner authorization
- All members have equal proposal creation rights
- Voting and execution are permissionless after validation

### Voting Integrity
- One vote per member per proposal (enforced via map keys)
- Votes are immutable once cast
- Weight is locked at vote time (prevents manipulation via weight changes)
- Double-voting attempts return error without state modification

### Time-Lock Mechanisms
- Voting periods enforce cooling-off and deliberation time
- Escrow periods prevent immediate execution of controversial changes
- Block-height based timing provides predictable, manipulation-resistant delays

### Proposal Execution
- Execution requires finalization first (two-step process)
- Only approved proposals can be executed
- Escrow period must elapse before execution
- Executed flag prevents re-execution

### Known Limitations
- Contract does not implement actual bylaw changes (requires external integration)
- No proposal cancellation mechanism once created
- Member removal does not invalidate existing votes
- No delegation or proxy voting support
- Weight changes do not retroactively affect cast votes

### Audit Recommendations
Before production use, consider professional security audit covering:
- Integer overflow/underflow scenarios
- Access control edge cases
- State consistency under concurrent transactions
- Economic attack vectors related to voting weight manipulation
- Time-based attack scenarios (block withholding, etc.)

## Development

### Project Structure
```
AssocVote/
├── README.md
└── AssocVote_contract/
    ├── contracts/
    │   └── AssocVote.clar          # Main contract
    ├── tests/
    │   └── AssocVote.test.ts       # Test suite
    ├── Clarinet.toml               # Project configuration
    ├── package.json                # Dependencies
    └── tsconfig.json               # TypeScript config
```

### Testing Best Practices
- Test all error conditions
- Verify quorum and threshold calculations
- Test boundary conditions (exact quorum, exact threshold)
- Validate time-lock enforcement
- Test member weight updates and their effects

### Contributing
Contributions are welcome! Please ensure:
- All tests pass
- Code follows Clarity best practices
- Security implications are documented
- Changes maintain backward compatibility where possible

## License

ISC

## Support

For questions, issues, or contributions, please open an issue in the project repository.

## Acknowledgments

Built with Clarity on Stacks blockchain, leveraging Bitcoin's security for residential association governance.
