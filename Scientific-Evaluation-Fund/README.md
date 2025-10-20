# Decentralized Research Grant Protocol

## Overview

The Decentralized Research Grant Protocol is a transparent, automated blockchain-based system for peer-reviewed research funding allocation. This smart contract enables researchers to submit proposals that are evaluated by authorized experts, with funding distributed automatically based on consensus scoring that meets approval thresholds.

## Key Features

- **Transparent Proposal Submission**: Researchers can submit detailed research proposals with funding requests
- **Peer Review System**: Authorized evaluators score proposals across multiple criteria
- **Automated Funding**: Approved proposals receive automatic fund disbursement
- **Performance Tracking**: Built-in reputation and statistics tracking for evaluators
- **Configurable Parameters**: Adjustable thresholds and evaluation windows

## Technical Specifications

### Configuration Constants

- **Proposal Title Length**: Maximum 200 characters
- **Proposal Description Length**: Maximum 2000 characters
- **Funding Range**: 1,000,000 to 100,000,000,000 microSTX
- **Evaluation Window**: 144 blocks
- **Minimum Evaluator Quorum**: 3 evaluators
- **Maximum Score**: 100 points
- **Approval Threshold**: 70 points (average)
- **Treasury Ceiling**: 1,000,000,000,000 microSTX

### Evaluation Scoring Components

Proposals are evaluated across four weighted dimensions:

1. **Technical Merit** (25% weight)
2. **Innovation** (30% weight)
3. **Feasibility** (25% weight)
4. **Impact** (20% weight)

Each component is scored from 0-100, and the final score is a weighted average.

## Core Functionality

### For Researchers

#### Create Research Proposal

Submit a new research proposal for evaluation.

```clarity
(create-research-proposal 
    (title (string-ascii 200)) 
    (description (string-ascii 2000)) 
    (funding-requested uint))
```

**Requirements**:
- Title must be 1-200 characters
- Description must be 1-2000 characters
- Funding amount must be within valid range

**Returns**: Proposal ID

### For Evaluators

#### Submit Proposal Evaluation

Authorized evaluators can score proposals during the evaluation window.

```clarity
(submit-proposal-evaluation 
    (proposal-id uint) 
    (technical-score uint) 
    (innovation-score uint) 
    (feasibility-score uint) 
    (impact-score uint))
```

**Requirements**:
- Must be an authorized evaluator
- All scores must be 0-100
- Cannot vote twice on the same proposal
- Must submit within evaluation window (144 blocks)

**Returns**: Calculated composite score

### Administrative Functions

#### Complete Proposal Evaluation

Finalize the evaluation process and determine approval status.

```clarity
(complete-proposal-evaluation (proposal-id uint))
```

**Requirements**:
- Evaluation window must be closed
- Minimum quorum of 3 evaluations required
- Proposal must still be in "pending" status

**Returns**: Final score and status (approved/rejected)

#### Execute Grant Disbursement

Transfer funds to researcher for approved proposals.

```clarity
(execute-grant-disbursement (proposal-id uint))
```

**Requirements**:
- Proposal must have "approved" status
- Proposal must not have been previously funded
- Sufficient treasury balance required

**Returns**: Amount disbursed

#### Authorize Evaluator

Grant evaluation privileges to qualified reviewers (contract owner only).

```clarity
(authorize-evaluator (evaluator principal))
```

#### Revoke Evaluator Authorization

Remove evaluation privileges (contract owner only).

```clarity
(revoke-evaluator-authorization (evaluator principal))
```

#### Deposit to Treasury

Add funds to the contract treasury for grant distribution.

```clarity
(deposit-to-treasury (amount uint))
```

**Requirements**:
- Amount must not cause treasury to exceed ceiling
- Amount must be greater than zero

## Read-Only Functions

### Get Proposal Details

```clarity
(get-proposal-details (proposal-id uint))
```

Returns complete proposal information including title, description, researcher, funding amount, status, and evaluation results.

### Get Evaluation Record

```clarity
(get-evaluation-record (proposal-id uint) (evaluator principal))
```

Returns detailed evaluation scores submitted by a specific evaluator for a proposal.

### Check Evaluator Authorization

```clarity
(check-evaluator-authorization (evaluator principal))
```

Verifies if a principal has active evaluator privileges.

### Get Protocol Statistics

```clarity
(get-protocol-statistics)
```

Returns current protocol metrics including next proposal ID, total grants distributed, and contract balance.

### Get Disbursement Record

```clarity
(get-disbursement-record (proposal-id uint))
```

Returns historical disbursement information for a specific proposal.

## Proposal Status Flow

1. **pending**: Initial state after submission, during evaluation window
2. **approved**: Meets or exceeds 70-point threshold after evaluation
3. **rejected**: Falls below 70-point threshold after evaluation
4. **funded**: Successfully disbursed to researcher

## Error Codes

- **u100**: Unauthorized access
- **u101**: Proposal not found
- **u102**: Invalid proposal title
- **u103**: Invalid proposal description
- **u104**: Invalid funding amount
- **u105**: Proposal already exists
- **u106**: Proposal already evaluated
- **u107**: Evaluation period not ended
- **u108**: Insufficient contract balance
- **u109**: Evaluator already voted
- **u110**: Invalid score
- **u111**: Not authorized evaluator
- **u112**: Proposal already funded
- **u113**: Proposal not approved
- **u114**: Evaluation period still active
- **u115**: Insufficient evaluations
- **u116**: Transfer failed
- **u117**: Invalid evaluator
- **u118**: Contract balance overflow

## Security Considerations

- Only the contract owner can authorize or revoke evaluators
- Evaluators cannot vote multiple times on the same proposal
- The contract enforces a maximum treasury ceiling to prevent overflow
- Evaluation window prevents premature funding decisions
- Minimum quorum requirement ensures adequate peer review
- All fund transfers are validated before execution

## Best Practices

### For Researchers
- Provide clear, detailed descriptions of research objectives
- Request realistic funding amounts within the valid range
- Monitor proposal status after submission

### For Evaluators
- Review proposals thoroughly before scoring
- Submit evaluations within the 144-block window
- Apply consistent standards across all evaluations
- Consider all four evaluation dimensions carefully

### For Administrators
- Maintain adequate treasury balance for approved proposals
- Vet evaluators carefully before authorization
- Monitor protocol statistics regularly
- Complete evaluations promptly after window closure