
RentCourt is a decentralized rental dispute resolution platform built on the Stacks blockchain using Clarity smart contracts. It provides a transparent, immutable system for landlords and tenants to resolve conflicts through community-based arbitration.

## Problem Statement

Traditional rental disputes are costly, time-consuming, and often biased. Tenants and landlords face challenges including:
- Expensive legal fees for minor disputes
- Lengthy court processes
- Lack of transparency in decision-making
- Difficulty proving deposit deductions or damage claims
- Unequal power dynamics

## Solution

RentCourt creates a blockchain-based arbitration system where:
- Landlords and tenants submit disputes with evidence
- Community arbitrators vote on outcomes
- All proceedings are recorded immutably on-chain
- Smart contracts enforce decisions automatically
- Reputation scores ensure accountability

## Core Features

### Dispute Management
- Create disputes with detailed descriptions and evidence hashes
- Support for multiple dispute types (deposits, damages, rent, maintenance, eviction)
- Time-bound response periods for both parties
- Automatic status transitions based on actions

### Arbitrator System
- Registration with stake requirements
- Case assignment based on availability and reputation
- Weighted voting mechanisms
- Reward distribution for participation
- Penalty system for malicious behavior

### Evidence Handling
- IPFS hash storage for documents and photos
- Timestamped submission tracking
- Party verification for authenticity
- Support for multiple evidence pieces per dispute

### Financial Management
- Deposit escrow during dispute resolution
- Automatic fund distribution based on verdicts
- Arbitrator fee collection
- Penalty enforcement

### Reputation System
- Performance tracking for all participants
- Win/loss records
- Response time metrics
- Arbitrator accuracy scoring

## Technical Architecture

### Smart Contract: `rent-court.clar`

**Data Structures:**
- Disputes: Comprehensive dispute records with parties, amounts, evidence, and status
- Arbitrators: Registration, stakes, cases handled, and reputation metrics
- Votes: Individual arbitrator decisions with reasoning
- Evidence: IPFS hashes linked to disputes
- Escrow: Locked funds awaiting resolution

**Key Functions:**
- Dispute lifecycle management (create, respond, resolve, appeal)
- Arbitrator registration and assignment
- Voting and verdict calculation
- Financial operations (escrow, distribution, penalties)
- Reputation calculations

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testnet deployment

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd rent-court

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Project Structure

```
rent-court/
├── contracts/
│   └── rent-court.clar
├── tests/
│   └── rent-court.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── docs/
│   ├── pr-description.md
│   ├── pr-title.txt
│   └── commit-message.txt
├── Clarinet.toml
├── package.json
└── README.md
```

## Usage Examples

### Creating a Dispute (Tenant)

```clarity
(contract-call? .rent-court create-dispute
  'SP2LANDLORD...  ;; landlord address
  u500000000      ;; disputed amount (500 STX)
  "Security deposit wrongfully withheld despite no damages"
  u1               ;; dispute type: deposit
)
```

### Submitting Evidence

```clarity
(contract-call? .rent-court submit-evidence
  u1  ;; dispute ID
  "QmX7fG9K2pL3nH8jM4rT6vW9zB1cD5eF2gH3iJ4kL5mN6o"  ;; IPFS hash
  "Move-in inspection photos showing pristine condition"
)
```

### Arbitrator Registration

```clarity
(contract-call? .rent-court register-arbitrator
  u100000000  ;; stake amount (100 STX)
)
```

### Casting a Vote

```clarity
(contract-call? .rent-court cast-vote
  u1      ;; dispute ID
  true    ;; vote for claimant (tenant)
  "Photographic evidence clearly demonstrates no damage occurred"
)
```

## Dispute Lifecycle

1. **Created** - Tenant initiates dispute with details and evidence
2. **Landlord Response** - Landlord has 7 days to respond with counter-evidence
3. **Arbitrator Assignment** - System assigns 3-5 arbitrators randomly
4. **Evidence Submission** - 14-day period for both parties to add evidence
5. **Voting Period** - Arbitrators review and vote within 7 days
6. **Verdict** - Majority decision determines outcome
7. **Resolution** - Smart contract automatically distributes funds
8. **Appeal** (optional) - Losing party can request review with additional stake

## Security Considerations

- Stake requirements prevent spam disputes
- Time locks ensure due process
- Multi-arbitrator system prevents single-point manipulation
- Evidence immutability via IPFS
- Reputation incentivizes honest participation
- Appeals process provides recourse

## Future Enhancements

- Integration with property management platforms
- Automated rent payment tracking
- Insurance pool for extreme cases
- Cross-chain compatibility
- Mobile application interface
- AI-assisted evidence analysis
- Multi-language support

## Contributing

Contributions are welcome! Please review dispute resolution processes carefully and ensure all financial logic is thoroughly tested.

## License

MIT License - See LICENSE file for details

## Contact

For questions or support, please open an issue in the repository.
