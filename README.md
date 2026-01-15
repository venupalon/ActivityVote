# ActivityVote

Decentralized decision platform for group activity planning and entertainment choices using preference voting and democratic activity funding mechanics.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

ActivityVote is a smart contract built on the Stacks blockchain using the Clarity programming language. It enables groups to collaboratively decide on activities through a democratic voting system with preference scoring and crowdfunded activity execution.

The platform allows users to:
- Create and join groups for collaborative decision-making
- Propose activities with funding goals
- Vote on activities using a 1-5 preference scale
- Contribute funds to activities they support
- Execute funded activities with automatic fund distribution

## Features

### Group Management
- **Create Groups**: Users can create new groups for organizing voters around common interests
- **Join/Leave Groups**: Flexible membership management with active status tracking
- **Member Tracking**: Automatic member count maintenance and membership verification

### Activity Lifecycle
- **Propose Activities**: Group members can propose new activities with titles, descriptions, funding goals, and voting durations
- **Preference Voting**: 1-5 scale voting system allowing nuanced preference expression
- **Democratic Funding**: Crowdfunded activity support from group members
- **Automatic Status Management**: Activities progress through defined lifecycle states

### Activity Status States
| Status | Value | Description |
|--------|-------|-------------|
| PROPOSED | 0 | Initial state when activity is created |
| VOTING | 1 | Active voting period |
| FUNDED | 2 | Voting passed and/or funding goal met |
| EXECUTED | 3 | Funds released to proposer |
| CANCELLED | 4 | Activity cancelled with refunds available |

### Financial Features
- **STX Contributions**: Native Stacks token support for activity funding
- **Platform Fees**: Configurable platform fee (default 1%, max 10%)
- **Refund Mechanism**: Contributors can claim refunds for cancelled activities
- **Automatic Fund Distribution**: Funds released to proposer upon execution

## Technical Specifications

| Property | Value |
|----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Token Standard | Native STX |
| Maximum Preference Score | 5 |
| Default Platform Fee | 100 basis points (1%) |
| Maximum Platform Fee | 1000 basis points (10%) |

### Data Structures

**Groups**
```clarity
{
  name: (string-ascii 64),
  creator: principal,
  member-count: uint,
  created-at: uint,
  is-active: bool
}
```

**Activities**
```clarity
{
  group-id: uint,
  title: (string-ascii 128),
  description: (string-ascii 256),
  proposer: principal,
  funding-goal: uint,
  current-funding: uint,
  status: uint,
  vote-count: uint,
  total-preference-score: uint,
  voting-deadline: uint,
  created-at: uint
}
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-ACTIVITY-NOT-FOUND | Activity ID does not exist |
| u102 | ERR-ACTIVITY-ALREADY-EXISTS | Duplicate activity or membership |
| u103 | ERR-VOTING-CLOSED | Voting period has ended |
| u104 | ERR-VOTING-STILL-OPEN | Voting period not yet concluded |
| u105 | ERR-ALREADY-VOTED | User has already voted on activity |
| u106 | ERR-INSUFFICIENT-FUNDS | Inadequate funds for operation |
| u107 | ERR-INVALID-AMOUNT | Amount must be greater than zero |
| u108 | ERR-ACTIVITY-NOT-FUNDED | Activity has not reached funded status |
| u109 | ERR-ACTIVITY-ALREADY-EXECUTED | Activity has already been executed |
| u110 | ERR-GROUP-NOT-FOUND | Group ID does not exist |
| u111 | ERR-NOT-GROUP-MEMBER | Caller is not a member of the group |
| u112 | ERR-INVALID-PREFERENCE | Preference score outside valid range |
| u113 | ERR-GROUP-ALREADY-EXISTS | Group already exists |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Stacks CLI](https://docs.stacks.co/docs/stacks-cli) (optional, for deployment)
- Node.js 14+ (for testing)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-username/ActivityVote.git
cd ActivityVote
```

2. Install dependencies:
```bash
clarinet integrate
```

3. Run tests:
```bash
clarinet test
```

4. Start local development console:
```bash
clarinet console
```

## Usage Examples

### Creating a Group

```clarity
;; Create a new group for weekend activity planning
(contract-call? .ActivityVote create-group "Weekend Warriors")
;; Returns: (ok u1) - the new group ID
```

### Joining a Group

```clarity
;; Join an existing group
(contract-call? .ActivityVote join-group u1)
;; Returns: (ok true)
```

### Proposing an Activity

```clarity
;; Propose a hiking trip with 100 STX funding goal and 1000 block voting period
(contract-call? .ActivityVote propose-activity
  u1                              ;; group-id
  "Mountain Hiking Trip"          ;; title
  "Weekend hiking adventure"      ;; description
  u100000000                      ;; funding-goal (100 STX in microSTX)
  u1000                           ;; voting-duration (in blocks)
)
;; Returns: (ok u1) - the new activity ID
```

### Voting on an Activity

```clarity
;; Vote with preference score of 5 (strongly support)
(contract-call? .ActivityVote vote-on-activity u1 u5)
;; Returns: (ok true)

;; Vote with preference score of 2 (low preference)
(contract-call? .ActivityVote vote-on-activity u1 u2)
;; Returns: (ok true)
```

### Contributing Funds

```clarity
;; Contribute 10 STX to an activity
(contract-call? .ActivityVote fund-activity u1 u10000000)
;; Returns: (ok true)
```

### Finalizing Voting

```clarity
;; Finalize voting after deadline passes
(contract-call? .ActivityVote finalize-voting u1)
;; Returns: (ok u4) - average preference score
```

### Executing an Activity

```clarity
;; Release funds to proposer (after funding goal met)
(contract-call? .ActivityVote execute-activity u1)
;; Returns: (ok u99000000) - payout amount after fee
```

### Querying Activity Status

```clarity
;; Get activity details
(contract-call? .ActivityVote get-activity u1)

;; Check if voting is open
(contract-call? .ActivityVote is-voting-open u1)

;; Get funding progress percentage
(contract-call? .ActivityVote get-funding-progress u1)

;; Get activity average score
(contract-call? .ActivityVote get-activity-score u1)
```

## Contract Functions

### Public Functions - Group Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-group` | `name: (string-ascii 64)` | Creates a new group and adds creator as first member |
| `join-group` | `group-id: uint` | Joins an existing group |
| `leave-group` | `group-id: uint` | Leaves a group (deactivates membership) |

### Public Functions - Activity Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `propose-activity` | `group-id, title, description, funding-goal, voting-duration` | Creates a new activity proposal |
| `vote-on-activity` | `activity-id: uint, preference-score: uint` | Casts a preference vote (1-5 scale) |
| `fund-activity` | `activity-id: uint, amount: uint` | Contributes STX to activity funding |
| `finalize-voting` | `activity-id: uint` | Closes voting and determines outcome |
| `execute-activity` | `activity-id: uint` | Releases funds to proposer |
| `cancel-activity` | `activity-id: uint` | Cancels activity (proposer/owner only) |
| `claim-refund` | `activity-id: uint` | Claims refund for cancelled activity |

### Admin Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `set-platform-fee` | `new-fee-bps: uint` | Updates platform fee (owner only, max 1000 bps) |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-group` | `group-id: uint` | Group details or none |
| `get-activity` | `activity-id: uint` | Activity details or none |
| `get-vote` | `activity-id: uint, voter: principal` | Vote details or none |
| `get-contribution` | `activity-id: uint, contributor: principal` | Contribution details or none |
| `check-membership` | `group-id: uint, user: principal` | Boolean membership status |
| `get-activity-score` | `activity-id: uint` | Average preference score |
| `get-activity-count` | none | Total activity count |
| `get-group-count` | none | Total group count |
| `get-platform-fee` | none | Current platform fee in basis points |
| `get-group-activity-count` | `group-id: uint` | Number of activities in group |
| `is-voting-open` | `activity-id: uint` | Boolean voting status |
| `get-funding-progress` | `activity-id: uint` | Funding percentage (0-100+) |

## Deployment Guide

### Testnet Deployment

1. Configure your Stacks testnet account in `settings/Devnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments apply -p deployments/default.devnet-plan.yaml
```

3. Or deploy manually using Stacks CLI:
```bash
stx deploy_contract ActivityVote_contract/contracts/ActivityVote.clar ActivityVote --testnet
```

### Mainnet Deployment

1. Ensure you have sufficient STX for deployment fees

2. Update deployment configuration for mainnet in `settings/Mainnet.toml`

3. Deploy using Clarinet:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

4. Verify deployment on Stacks Explorer:
   - Testnet: https://explorer.stacks.co/?chain=testnet
   - Mainnet: https://explorer.stacks.co/

### Post-Deployment Verification

```clarity
;; Verify contract is deployed and accessible
(contract-call? .ActivityVote get-platform-fee)
;; Expected: u100

(contract-call? .ActivityVote get-activity-count)
;; Expected: u0
```

## Security Notes

### Access Control
- **Group Membership**: Only active group members can propose activities, vote, and contribute funds
- **Activity Cancellation**: Only the activity proposer or contract owner can cancel activities
- **Admin Functions**: Platform fee updates restricted to contract owner
- **Voting Restrictions**: Users can only vote once per activity

### Financial Security
- **STX Transfers**: All fund transfers use native `stx-transfer?` with proper error handling
- **Platform Fee Cap**: Maximum platform fee limited to 10% (1000 basis points)
- **Refund Protection**: Contributors can claim full refunds for cancelled activities
- **Funding Verification**: Activity execution requires funding goal to be met

### Voting Integrity
- **Single Vote Enforcement**: Each user can only vote once per activity
- **Deadline Enforcement**: Votes rejected after voting deadline
- **Preference Validation**: Preference scores validated to be within 1-5 range
- **Finalization Rules**: Voting can only be finalized after deadline passes

### Known Considerations
- **Block Height Timing**: Voting deadlines are based on Stacks block heights, not wall-clock time
- **No Vote Delegation**: Current implementation does not support vote delegation
- **Refund Timing**: Refunds must be claimed individually by each contributor
- **Contract Owner**: The deploying address becomes the permanent contract owner

### Best Practices
- Always verify group membership before attempting operations
- Check voting status before casting votes
- Monitor funding progress before executing activities
- Keep track of voting deadlines using block height queries

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

For questions, issues, or contributions, please open an issue on the GitHub repository.
