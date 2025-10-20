# MilestoneStack

A decentralized project milestone invoicing protocol built on the Stacks blockchain with staged payment releases and deliverable verification requirements.

## Overview

MilestoneStack enables trustless project-based payments between clients and contractors through a milestone-driven workflow. The protocol ensures that payments are only released upon successful completion and verification of deliverables, providing protection for both parties in the transaction.

## Features

- **Project Management**: Create and track projects with defined budgets and contractor assignments
- **Milestone Tracking**: Break down projects into individual milestones with specific deliverables and payment amounts
- **Deliverable Verification**: Contractors submit work with cryptographic hash proofs for client verification
- **Staged Payments**: Funds are released incrementally as milestones are completed and verified
- **Status Workflow**: Clear state transitions from pending to submitted, verified, and paid
- **Rejection Mechanism**: Clients can reject unsatisfactory deliverables with documented reasons
- **Progress Monitoring**: Real-time tracking of project completion and payment status
- **Access Control**: Role-based permissions ensuring only authorized parties can perform actions

## Technical Specifications

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity v3
- **Contract Version**: 1.0.0
- **Payment Token**: STX (Stacks native token)

### Data Structures

#### Project
- `project-id`: Unique identifier
- `client`: Principal address of the project client
- `contractor`: Principal address assigned to the project
- `total-amount`: Total project budget in microSTX
- `paid-amount`: Cumulative amount paid to date
- `title`: Project name (max 100 characters)
- `status`: Current state (active/completed)
- `created-at`: Block height at creation

#### Milestone
- `milestone-id`: Unique identifier
- `project-id`: Associated project reference
- `title`: Milestone name (max 100 characters)
- `description`: Detailed description (max 500 characters)
- `amount`: Payment amount for this milestone in microSTX
- `status`: Current state (pending/submitted/verified/rejected/paid)
- `deliverable-hash`: SHA-256 hash of submitted deliverable
- `verified`: Boolean verification status
- `released`: Boolean payment release status
- `created-at`: Block height at creation
- `completed-at`: Block height when deliverable was submitted
- `verified-at`: Block height when client verified

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- Node.js and npm (for package management)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd MilestoneStack
```

2. Navigate to the contract directory:
```bash
cd MilestoneStack_contract
```

3. Install dependencies:
```bash
npm install
```

4. Check contract syntax:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Creating a Project

Clients create a project by specifying the contractor, total budget, and project title:

```clarity
(contract-call? .MilestoneStack create-project
  'ST1CONTRACTOR_ADDRESS
  u10000000  ;; 10 STX in microSTX
  "Website Development Project")
```

**Returns**: `(ok u0)` where `u0` is the project-id

### Creating a Milestone

Either the client or contractor can create milestones for a project:

```clarity
(contract-call? .MilestoneStack create-milestone
  u0  ;; project-id
  "Homepage Design"
  u"Complete responsive homepage design with mobile support"
  u3000000)  ;; 3 STX payment for this milestone
```

**Returns**: `(ok u0)` where `u0` is the milestone-id

### Submitting a Deliverable

Contractors submit completed work with a cryptographic hash of the deliverable:

```clarity
(contract-call? .MilestoneStack submit-deliverable
  u0  ;; milestone-id
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef)
```

**Returns**: `(ok true)`

### Verifying a Milestone

Clients verify submitted deliverables that meet requirements:

```clarity
(contract-call? .MilestoneStack verify-milestone
  u0)  ;; milestone-id
```

**Returns**: `(ok true)`

### Releasing Payment

Clients release payment for verified milestones (payment automatically transfers to contractor):

```clarity
(contract-call? .MilestoneStack release-payment
  u0)  ;; milestone-id
```

**Returns**: `(ok true)`

**Note**: This function transfers STX from the client to the contractor, so the client must have sufficient balance.

### Rejecting a Deliverable

Clients can reject deliverables that don't meet requirements:

```clarity
(contract-call? .MilestoneStack reject-milestone
  u0  ;; milestone-id
  u"Design does not match approved wireframes")
```

**Returns**: `(ok true)`

After rejection, the contractor can resubmit with `submit-deliverable`.

### Completing a Project

Clients mark projects as complete when all work is finished:

```clarity
(contract-call? .MilestoneStack complete-project
  u0)  ;; project-id
```

**Returns**: `(ok true)`

### Reading Project Data

Query project details:

```clarity
(contract-call? .MilestoneStack get-project u0)
```

Query milestone details:

```clarity
(contract-call? .MilestoneStack get-milestone u0)
```

Check project progress (percentage):

```clarity
(contract-call? .MilestoneStack get-project-progress u0)
```

**Returns**: `(ok u30)` representing 30% completion

Get milestone count for a project:

```clarity
(contract-call? .MilestoneStack get-milestone-count u0)
```

Check if milestone is ready for payment:

```clarity
(contract-call? .MilestoneStack is-milestone-payable u0)
```

**Returns**: `(ok true)` if verified and not yet paid

## Contract Functions Documentation

### Public Functions

#### create-project
```clarity
(define-public (create-project
  (contractor principal)
  (total-amount uint)
  (title (string-ascii 100)))
```
**Description**: Creates a new project with specified contractor and budget.

**Parameters**:
- `contractor`: Principal address of the contractor
- `total-amount`: Total project budget in microSTX (must be > 0)
- `title`: Project title (max 100 ASCII characters)

**Access**: Anyone (becomes the client)

**Returns**: `(ok project-id)` or error

**Errors**:
- `err-invalid-amount (u109)`: Amount must be greater than zero

---

#### create-milestone
```clarity
(define-public (create-milestone
  (project-id uint)
  (title (string-ascii 100))
  (description (string-utf8 500))
  (amount uint))
```
**Description**: Creates a milestone within a project.

**Parameters**:
- `project-id`: ID of the parent project
- `title`: Milestone title (max 100 ASCII characters)
- `description`: Detailed description (max 500 UTF-8 characters)
- `amount`: Payment amount for this milestone in microSTX

**Access**: Client or contractor of the project

**Returns**: `(ok milestone-id)` or error

**Errors**:
- `err-not-found (u101)`: Project doesn't exist
- `err-unauthorized (u102)`: Caller is not client or contractor
- `err-invalid-amount (u109)`: Amount is zero or exceeds remaining budget

---

#### submit-deliverable
```clarity
(define-public (submit-deliverable
  (milestone-id uint)
  (deliverable-hash (buff 32)))
```
**Description**: Contractor submits completed work with cryptographic hash proof.

**Parameters**:
- `milestone-id`: ID of the milestone being submitted
- `deliverable-hash`: SHA-256 hash of the deliverable (32 bytes)

**Access**: Contractor only

**Returns**: `(ok true)` or error

**Errors**:
- `err-not-found (u101)`: Milestone doesn't exist
- `err-unauthorized (u102)`: Caller is not the contractor
- `err-invalid-status (u104)`: Milestone must be in "pending" status

---

#### verify-milestone
```clarity
(define-public (verify-milestone (milestone-id uint))
```
**Description**: Client verifies that the submitted deliverable meets requirements.

**Parameters**:
- `milestone-id`: ID of the milestone to verify

**Access**: Client only

**Returns**: `(ok true)` or error

**Errors**:
- `err-not-found (u101)`: Milestone doesn't exist
- `err-unauthorized (u102)`: Caller is not the client
- `err-invalid-status (u104)`: Milestone must be in "submitted" status
- `err-already-verified (u107)`: Milestone already verified

---

#### release-payment
```clarity
(define-public (release-payment (milestone-id uint))
```
**Description**: Client releases payment to contractor for verified milestone.

**Parameters**:
- `milestone-id`: ID of the milestone to pay

**Access**: Client only

**Returns**: `(ok true)` or error

**Errors**:
- `err-not-found (u101)`: Milestone doesn't exist
- `err-unauthorized (u102)`: Caller is not the client
- `err-milestone-not-completed (u106)`: Milestone not verified
- `err-already-released (u108)`: Payment already released

**Side Effects**: Transfers STX from client to contractor

---

#### reject-milestone
```clarity
(define-public (reject-milestone
  (milestone-id uint)
  (reason (string-utf8 500)))
```
**Description**: Client rejects deliverable with documented reason.

**Parameters**:
- `milestone-id`: ID of the milestone to reject
- `reason`: Explanation for rejection (max 500 UTF-8 characters)

**Access**: Client only

**Returns**: `(ok true)` or error

**Errors**:
- `err-not-found (u101)`: Milestone doesn't exist
- `err-unauthorized (u102)`: Caller is not the client
- `err-invalid-status (u104)`: Milestone must be in "submitted" status

---

#### complete-project
```clarity
(define-public (complete-project (project-id uint))
```
**Description**: Marks project as completed.

**Parameters**:
- `project-id`: ID of the project to complete

**Access**: Client only

**Returns**: `(ok true)` or error

**Errors**:
- `err-not-found (u101)`: Project doesn't exist
- `err-unauthorized (u102)`: Caller is not the client
- `err-invalid-status (u104)`: Project must be in "active" status

---

### Read-Only Functions

#### get-project
```clarity
(define-read-only (get-project (project-id uint))
```
**Description**: Retrieves project details.

**Returns**: `(ok (some project-data))` or `(ok none)`

---

#### get-milestone
```clarity
(define-read-only (get-milestone (milestone-id uint))
```
**Description**: Retrieves milestone details.

**Returns**: `(ok (some milestone-data))` or `(ok none)`

---

#### get-project-milestone
```clarity
(define-read-only (get-project-milestone (project-id uint) (index uint))
```
**Description**: Gets milestone ID by project and index.

**Returns**: `(ok (some {milestone-id: uint}))` or `(ok none)`

---

#### get-milestone-count
```clarity
(define-read-only (get-milestone-count (project-id uint))
```
**Description**: Returns total number of milestones for a project.

**Returns**: `(ok (some {count: uint}))` or `(ok none)`

---

#### get-project-progress
```clarity
(define-read-only (get-project-progress (project-id uint))
```
**Description**: Calculates project completion percentage (0-100).

**Returns**: `(ok percentage)` where percentage is based on paid vs total amount

---

#### is-milestone-payable
```clarity
(define-read-only (is-milestone-payable (milestone-id uint))
```
**Description**: Checks if milestone is verified and ready for payment.

**Returns**: `(ok true)` if verified and not paid, `(ok false)` otherwise

---

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy and interact with the contract in the REPL environment.

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

3. Verify deployment on [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Ensure thorough testing on testnet before mainnet deployment

3. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

4. Verify deployment on [Stacks Explorer](https://explorer.stacks.co/)

## Workflow Example

A typical project workflow follows these stages:

1. **Project Initialization**
   - Client creates project with `create-project`
   - Client and contractor agree on milestones

2. **Milestone Setup**
   - Milestones created with `create-milestone`
   - Each milestone has specific deliverable and payment amount

3. **Work Execution**
   - Contractor completes work for a milestone
   - Contractor submits deliverable with `submit-deliverable`

4. **Review Process**
   - Client reviews the submitted work
   - Client either verifies with `verify-milestone` or rejects with `reject-milestone`

5. **Payment Release**
   - For verified milestones, client calls `release-payment`
   - STX automatically transfers to contractor

6. **Project Completion**
   - Steps 3-5 repeat for each milestone
   - Client marks project complete with `complete-project`

## Security Notes

### Best Practices

1. **Deliverable Hashing**: Always hash deliverables off-chain before submitting. Use SHA-256 for consistency.

2. **Amount Validation**: The contract validates that milestone amounts don't exceed project budgets, but clients should verify total milestone amounts match project scope.

3. **Sequential Verification**: Consider verifying and releasing payments in milestone order to maintain project progression.

4. **Sufficient Balance**: Clients must maintain sufficient STX balance to release payments when calling `release-payment`.

### Security Considerations

1. **Access Control**: All state-changing functions verify caller permissions (client or contractor roles).

2. **State Validation**: Status checks prevent invalid state transitions (e.g., can't verify a rejected milestone).

3. **Double Payment Protection**: The `released` flag and status checks prevent double payments.

4. **Amount Bounds**: Contract enforces that cumulative milestone amounts cannot exceed project total.

5. **No Emergency Stop**: This contract does not include a pause mechanism. Ensure complete testing before deployment.

### Known Limitations

1. **No Dispute Resolution**: The contract provides rejection mechanisms but no built-in arbitration for disputes.

2. **No Refund Mechanism**: Once created, project funds allocation cannot be reduced. Plan budgets carefully.

3. **No Time Locks**: The contract doesn't enforce deadlines. Consider implementing time-based logic if needed.

4. **Single Contractor**: Each project supports only one contractor. For team projects, consider using a multi-sig wallet as the contractor.

5. **Payment Token**: Only STX is supported. No SIP-010 fungible token support.

## Error Codes Reference

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Reserved for owner-only operations |
| u101 | err-not-found | Project or milestone not found |
| u102 | err-unauthorized | Caller lacks permission for this action |
| u103 | err-already-exists | Entity already exists |
| u104 | err-invalid-status | Invalid status for requested operation |
| u105 | err-insufficient-funds | Insufficient funds for operation |
| u106 | err-milestone-not-completed | Milestone not completed or verified |
| u107 | err-already-verified | Milestone already verified |
| u108 | err-already-released | Payment already released |
| u109 | err-invalid-amount | Invalid or zero amount specified |

## License

Please refer to the LICENSE file in the repository for licensing information.

## Contributing

Contributions are welcome. Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with detailed description

## Support

For issues, questions, or contributions, please open an issue on the project repository.

---

**Version**: 1.0.0
**Last Updated**: 2024
**Blockchain**: Stacks
**Language**: Clarity v3
