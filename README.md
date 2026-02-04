A blockchain-based solution for tracking medical supplies in hospital environments, ensuring transparency, accountability, and real-time monitoring of inventory levels and expiration dates.

## Overview

This smart contract system provides hospitals and medical facilities with a decentralized platform to manage their medical supply inventory. The system tracks critical information including stock levels, expiration dates, batch numbers, supplier information, and movement history across different hospital departments.

## Core Features

### Supply Management
- Register new medical supplies with detailed metadata
- Track batch numbers and manufacturing details
- Monitor stock levels across multiple storage locations
- Record supplier and manufacturer information
- Set and monitor reorder thresholds

### Expiry Monitoring
- Automatic expiration date tracking
- Alert system for supplies nearing expiration
- Expired item flagging and removal tracking
- Batch-level expiry management

### Movement Tracking
- Record supply transfers between departments
- Track dispensing events with timestamps
- Maintain complete audit trail
- Department-level inventory visibility

### Access Control
- Role-based permissions (admin, manager, staff)
- Department-specific access controls
- Secure supply registration and updates
- Authorized personnel tracking

### Verification System
- On-chain verification of supply authenticity
- Batch traceability from manufacturer to patient
- Tampering prevention through immutable records
- Quality assurance checkpoints

## Contract Architecture

The system uses a single comprehensive smart contract that manages:
- Supply catalog with unique identifiers
- Inventory tracking per location
- Expiration monitoring and alerts
- Movement history and audit logs
- User permissions and roles
- Department registry

## Data Structures

### Supply Record
- Supply ID (unique identifier)
- Name and description
- Category (medication, equipment, consumable, etc.)
- Manufacturer and supplier details
- Batch number
- Manufacturing and expiration dates
- Storage requirements
- Reorder level
- Current status

### Inventory Entry
- Supply reference
- Location/department
- Current quantity
- Reserved quantity
- Last updated timestamp
- Responsible personnel

### Movement Log
- Transaction ID
- Supply reference
- From/to locations
- Quantity moved
- Movement type (receipt, transfer, dispensing, disposal)
- Authorized by
- Timestamp
- Notes

## Usage

### For Hospital Administrators
- Register new supplies entering the facility
- Set up departments and storage locations
- Assign roles and permissions to staff
- Monitor overall inventory status
- Generate expiry reports

### For Department Managers
- View department inventory
- Request transfers from other departments
- Update stock levels after usage
- Flag discrepancies or issues
- Review movement history

### For Staff
- Check supply availability
- Record dispensing events
- Verify supply authenticity
- Update quantities after stock counts

## Security Features

- Immutable audit trail prevents data manipulation
- Role-based access prevents unauthorized changes
- Batch-level tracking enables recall capabilities
- Timestamp verification ensures data integrity
- Multi-signature support for high-value items

## Compliance Benefits

- Meets regulatory requirements for record keeping
- Provides transparent chain of custody
- Enables quick recall responses
- Supports quality audits
- Demonstrates proper inventory management

## Technical Requirements

- Clarinet CLI for development and testing
- Clarity smart contract language
- Stacks blockchain for deployment

## Getting Started

1. Install Clarinet CLI
2. Clone this repository
3. Run `clarinet check` to verify contract syntax
4. Run `clarinet test` to execute test suite
5. Deploy to devnet for testing

## Project Structure

```
medical-supply-tracker/
├── contracts/
│   └── supply-chain.clar
├── tests/
│   └── supply-chain.test.ts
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

## Future Enhancements

- Integration with IoT sensors for temperature monitoring
- Automated reordering based on consumption patterns
- Analytics dashboard for usage trends
- Mobile app for barcode scanning
- Integration with hospital management systems
- Multi-facility network support

## License

MIT License

## Support

For technical support or questions about deployment, please refer to the Clarinet documentation or open an issue in this repository.
