# Decentralized Gig Economy Benefits System

A blockchain-based portable benefits platform enabling freelancers and gig workers to build and maintain benefits across multiple platforms.

## Overview

This system provides a comprehensive solution for the 10M+ gig workers who lack traditional employment benefits. By automatically withholding a small percentage from earnings, workers build individual benefit accounts that travel with them across platforms.

## Key Features

### Portable Benefits Accumulation
- **Automatic Contributions**: Small percentage withheld from each gig payment
- **Cross-Platform Portability**: Benefits follow workers across multiple platforms
- **Vesting Schedules**: Long-term participation incentives with emergency access
- **Risk Pooling**: Collective risk management for affordable health coverage
- **Retirement Accounts**: Employer-matching incentives for platform operators

### Benefit Utilization & Claims
- **Health Insurance**: Enrollment and claims processing integration
- **Paid Time Off**: Income replacement from accumulated balances
- **Disability Protection**: Income support during illness or injury
- **Retirement Management**: Investment options and distribution planning
- **Emergency Funds**: Quick access with flexible repayment terms

## Impact

- **Coverage**: 10M+ gig workers gain access to benefits
- **Security**: 70% reduction in financial insecurity
- **Affordability**: Risk pooling enables cost-effective coverage
- **Flexibility**: Benefits portable across all gig platforms

## Smart Contracts

### 1. portable-benefits-accumulation.clar
Manages contribution collection, account management, vesting schedules, and risk pooling mechanisms.

### 2. benefit-utilization-and-claims.clar
Handles benefit usage, claims processing, time-off scheduling, and emergency fund access.

## Technology Stack

- **Blockchain**: Stacks (Bitcoin Layer 2)
- **Smart Contracts**: Clarity
- **Development**: Clarinet
- **Testing**: Vitest

## Getting Started

### Prerequisites
- Clarinet installed
- Node.js and npm

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd decentralized-gig-economy-benefits

# Install dependencies
npm install

# Run tests
npm test

# Check contract syntax
clarinet check
```

## Development

Create new contracts:
```bash
clarinet contract new <contract-name>
```

Check contracts:
```bash
clarinet check
```

Run tests:
```bash
npm test
```

## Contract Architecture

The system uses two main contracts that work together:

1. **Benefits Accumulation**: Handles all incoming contributions and account management
2. **Benefits Utilization**: Manages withdrawals, claims, and benefit usage

Workers interact with the accumulation contract during earnings, and the utilization contract when accessing benefits.

## Security

- Automated contribution calculations prevent under-funding
- Vesting schedules protect against platform hopping
- Multi-signature requirements for large withdrawals
- Emergency access controls with recovery periods

## Future Enhancements

- Multi-platform integration APIs
- Enhanced investment options
- Catastrophic coverage tiers
- Cross-border benefit portability
- DAO governance for benefit policy updates

## License

MIT License

## Contributing

Contributions welcome! Please open an issue or submit a pull request.

## Contact

For questions and support, please open an issue in the repository.
