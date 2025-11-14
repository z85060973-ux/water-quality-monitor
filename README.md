
A decentralized system for tracking and storing water quality test results on the blockchain, enabling transparent community oversight of local water sources.

## Overview

This smart contract provides an immutable record-keeping system for water quality assessments. Communities, testing facilities, and environmental agencies can submit verified water test data that becomes permanently accessible to the public. The system maintains detailed sampling records including location coordinates, chemical compositions, bacterial counts, and compliance status.

## Core Features

### Water Sample Recording
- Submit comprehensive test results from any water source
- Store GPS coordinates for precise location tracking
- Record multiple chemical and biological parameters
- Track pH levels, dissolved oxygen, turbidity, and contaminant concentrations
- Timestamp each submission for historical analysis

### Data Verification
- Authorized testing facilities can verify submitted reports
- Multi-level verification system ensures data integrity
- Support for laboratory certifications and accreditation tracking
- Flag suspicious or anomalous readings for review

### Public Access
- Anyone can query historical test results by location
- Search by tester address, sample ID, or geographic area
- View compliance trends over time
- Export data for independent analysis

### Alert System
- Automatic flagging of readings exceeding safe thresholds
- Priority alerts for bacterial contamination
- Track violation history for specific water sources
- Community notification system for critical issues

## Technical Architecture

Built entirely in Clarity for the Stacks blockchain, this contract uses maps for efficient data storage and retrieval. All water quality parameters are stored as uint values for precision and consistency. Location data uses integer representations of GPS coordinates to maintain accuracy while working within blockchain constraints.

## Use Cases

- Municipal water supply monitoring
- Private well testing records
- Lake and river environmental tracking
- Beach water safety assessment
- Industrial discharge compliance
- Agricultural runoff monitoring
- Emergency contamination response

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity and Stacks blockchain

### Installation

```bash
clarinet check
clarinet test
```

### Running Tests

```bash
clarinet test
```

## Data Structure

Each water quality report contains:
- Unique sample identifier
- Submitter wallet address
- GPS coordinates (latitude/longitude)
- Collection timestamp
- pH level
- Dissolved oxygen (mg/L)
- Turbidity (NTU)
- Total coliform count
- E. coli presence
- Lead concentration
- Arsenic levels
- Nitrate levels
- Verification status
- Compliance flags

## Security Considerations

The contract includes permission controls to prevent unauthorized modifications. Only designated verifiers can approve or flag reports. Sample data is immutable once submitted to ensure historical integrity.

## License

MIT License - Free for community use and adaptation
