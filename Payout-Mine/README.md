# Mining Insurance Automation Smart Contract

## Overview

This smart contract automates insurance policies for mining operations on the Stacks blockchain. It provides comprehensive functionality for policy creation, premium payments, claims processing, and automated payouts for mining equipment and operations insurance.

## Features

- **Automated Policy Management**: Create and manage insurance policies with customizable coverage amounts, risk levels, and durations
- **Premium Payment System**: Monthly premium collection with grace periods and automatic policy status updates
- **Claims Processing**: Submit, assess, and process insurance claims with authorized assessor verification
- **Risk Assessment**: Three-tier risk level system (Low, Medium, High) affecting premium calculations
- **Equipment Coverage**: Specific coverage for mining equipment with valuation tracking
- **Multi-stakeholder Access**: Separate roles for policy holders, assessors, and contract owner

## Contract Structure

### Constants

- **Policy Status**: ACTIVE (1), EXPIRED (2), CANCELLED (3)
- **Claim Status**: PENDING (1), APPROVED (2), REJECTED (3), PAID (4)
- **Risk Levels**: LOW (1), MEDIUM (2), HIGH (3)
- **Minimum Premium**: 1 STX (1,000,000 microSTX)

### Data Storage

- **Policies Map**: Stores policy details including holder, coverage, premiums, risk levels, and mining site information
- **Claims Map**: Manages claim submissions, assessments, and payout information
- **Premium Payments Map**: Tracks payment history and periods
- **Authorized Assessors Map**: Controls access for claim assessment
- **Policy Holders Map**: Maps holders to their active policies

## Core Functions

### Policy Management

#### `create-policy`
Creates a new insurance policy with the following parameters:
- `coverage-amount`: Maximum coverage amount in microSTX
- `risk-level`: Risk assessment (1-3)
- `duration`: Policy duration in blocks
- `mining-site`: Description of the mining location
- `equipment-value`: Total value of covered equipment

**Validation**:
- Coverage amount must be greater than 0
- Risk level must be valid (1-3)
- Mining site description required
- Premium must meet minimum threshold
- Initial premium payment required

#### `pay-premium`
Allows policy holders to pay monthly premiums:
- Validates policy ownership
- Checks policy active status
- Updates last payment timestamp
- Maintains contract balance

#### `cancel-policy`
Enables policy holders to cancel their active policies:
- Validates policy ownership
- Updates policy status to cancelled
- Does not provide refunds

### Claims Processing

#### `submit-claim`
Policy holders can submit insurance claims:
- `policy-id`: Reference to the insured policy
- `claim-amount`: Requested payout amount
- `description`: Incident description (max 500 characters)
- `incident-block`: Block height when incident occurred

**Validation**:
- Policy must be active and premiums current
- Claim amount cannot exceed coverage
- Incident must have occurred within policy period
- Only policy holder can submit claims

#### `assess-claim`
Authorized assessors evaluate submitted claims:
- `claim-id`: Claim to assess
- `approved`: Assessment decision
- `payout-amount`: Approved payout amount

**Requirements**:
- Only authorized assessors can assess claims
- Claims can only be assessed once
- Payout cannot exceed claimed amount
- Automatic payout processing for approved claims

### Administrative Functions

#### `authorize-assessor`
Contract owner can authorize claim assessors:
- Grants assessment permissions
- Enables decentralized claim processing
- Owner-only function

#### `withdraw-funds`
Contract owner can withdraw contract funds:
- Must not exceed contract balance
- Owner-only function
- Maintains operational reserves

#### `set-minimum-premium`
Updates minimum premium requirements:
- Owner-only function
- Must be greater than 0
- Affects future policy creation

## Read-Only Functions

### Information Retrieval

- `get-policy`: Retrieve policy details by ID
- `get-claim`: Retrieve claim details by ID
- `get-holder-policies`: List active policies for a holder
- `is-authorized-assessor`: Check assessor authorization status
- `get-contract-balance`: View current contract balance
- `get-next-policy-id`: Get next available policy ID
- `get-next-claim-id`: Get next available claim ID
- `is-policy-valid`: Check if policy is active and premiums current
- `get-premium-quote`: Calculate premium for given parameters

## Premium Calculation

Premiums are calculated using the formula:
```
base-rate = coverage-amount / 100 (1% of coverage)
risk-multiplier = risk-level (1x, 2x, or 3x)
duration-factor = duration-blocks / 2100
premium = base-rate * risk-multiplier * duration-factor
```

## Security Features

### Input Validation
- All user inputs are validated before processing
- String length limits enforced
- Numerical bounds checking
- Principal validation for security

### Access Control
- Role-based permissions (owner, assessors, policy holders)
- Policy ownership verification
- Assessor authorization requirements

### Financial Security
- Balance verification before payouts
- Premium payment validation
- Contract fund protection

## Error Codes

- `u100`: Owner-only function
- `u101`: Record not found
- `u102`: Record already exists
- `u103`: Insufficient funds
- `u104`: Policy expired
- `u105`: Policy not active
- `u106`: Claim already processed
- `u107`: Invalid claim
- `u108`: Premium not paid
- `u109`: Invalid amount
- `u110`: Unauthorized access
- `u111`: Invalid input

## Usage Examples

### Creating a Policy
```clarity
(contract-call? .mining-insurance create-policy
  u50000000    ;; 50 STX coverage
  u2           ;; Medium risk
  u52560       ;; ~1 year duration
  "Site Alpha" ;; Mining site
  u30000000)   ;; 30 STX equipment value
```

### Submitting a Claim
```clarity
(contract-call? .mining-insurance submit-claim
  u1                           ;; Policy ID
  u10000000                    ;; 10 STX claim
  "Equipment damaged in flood" ;; Description
  u12345)                      ;; Incident block
```

### Paying Premium
```clarity
(contract-call? .mining-insurance pay-premium u1)
```

## Best Practices

### For Policy Holders
- Pay premiums on time to maintain coverage
- Provide accurate equipment valuations
- Submit claims promptly after incidents
- Keep detailed records of mining operations

### For Assessors
- Thoroughly investigate claims before assessment
- Document assessment decisions
- Process claims in a timely manner
- Maintain impartial evaluation standards

### For Contract Owner
- Monitor contract balance regularly
- Authorize reliable assessors
- Update minimum premiums as needed
- Ensure adequate reserves for claims

## Technical Requirements

- **Blockchain**: Stacks blockchain
- **Language**: Clarity smart contract language
- **Token**: STX (Stacks native token)
- **Block Time**: ~10 minutes average

## Limitations

- Maximum 100 active policies per holder
- String descriptions limited to 500 characters
- Mining site names limited to 100 characters
- Claims must be processed by authorized assessors
- No automatic policy renewal