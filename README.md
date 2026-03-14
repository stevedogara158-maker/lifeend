LifeEnd is an immutable blockchain-based registry for recording and verifying death certificates. This system provides a tamper-proof, transparent, and permanent record of end-of-life documentation on the Stacks blockchain using Clarity smart contracts.

## Features

- **Immutable Records**: Once registered, death certificates cannot be altered or deleted
- **Authorized Registrars**: Only approved entities (hospitals, government agencies) can register certificates
- **Verification System**: Public verification of death certificates using certificate IDs
- **Privacy Controls**: Sensitive information hashed while maintaining verifiability
- **Audit Trail**: Complete history of all registrations with timestamps
- **Multi-signature Support**: Critical operations require multiple authorized parties
- **Certificate Search**: Query certificates by deceased identity or certificate ID

## Smart Contract Architecture

### Main Contract: `death-certificate-registry`

The core contract manages:
- Death certificate registration
- Registrar authorization management
- Certificate verification and queries
- Access control and permissions

### Key Data Structures

- **Death Certificates**: Immutable records containing deceased information, death details, and registrar data
- **Registrar Registry**: Authorized entities permitted to register certificates
- **Certificate Index**: Efficient lookup system for certificates

## Use Cases

1. **Legal Proceedings**: Verify death for estate settlements and inheritance claims
2. **Insurance Claims**: Provide verifiable proof of death for policy payouts
3. **Government Records**: Maintain accurate population and vital statistics
4. **Identity Management**: Prevent identity theft of deceased individuals
5. **Medical Research**: Anonymous aggregate data for public health studies

## Installation

```bash
# Clone the repository
git clone <repository-url>
cd lifeend

# Check contracts
clarinet check

# Run tests
npm test
```

## Usage

### Register a Death Certificate

Only authorized registrars can register certificates:

```clarity
(contract-call? .death-certificate-registry register-death-certificate
  deceased-name
  deceased-id-hash
  date-of-death
  location
  cause-of-death-hash
  medical-certifier)
```

### Verify a Certificate

Anyone can verify a certificate exists:

```clarity
(contract-call? .death-certificate-registry get-certificate certificate-id)
```

### Add Authorized Registrar

Contract owner can authorize new registrars:

```clarity
(contract-call? .death-certificate-registry add-authorized-registrar registrar-principal name)
```

## Security Considerations

- Only authorized registrars can create certificates
- Certificates are immutable once created
- Sensitive data is hashed before storage
- Role-based access control for administrative functions
- Emergency pause functionality for contract owner

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Testing Framework**: Clarinet + Vitest
- **Minimum Clarity Version**: 2.0

## Development

```bash
# Add new contract
clarinet contract new <name>

# Check syntax
clarinet check

# Run tests
clarinet test

# Deploy to testnet
clarinet deploy --testnet
```

## License

MIT License

## Contributing

Contributions are welcome. Please submit pull requests with comprehensive tests.

## Support

For issues and questions, please open a GitHub issue.
