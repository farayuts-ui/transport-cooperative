
A blockchain-based platform enabling drivers to collectively own and operate transport fleets while sharing revenues proportionally.

## Overview

This smart contract system establishes a cooperative ownership model where drivers purchase membership stakes in transport fleets. Revenue from rides gets distributed among active drivers based on their ownership percentage and contribution metrics.

## Core Features

### Driver Membership
- Drivers acquire cooperative shares using STX tokens
- Each share represents fractional ownership in the fleet
- Membership status grants access to vehicles and revenue distribution

### Fleet Management
- Register vehicles with capacity, type, and operational status
- Track vehicle availability and assignment to drivers
- Monitor vehicle utilization and maintenance schedules

### Revenue Distribution
- Automatic profit allocation based on ownership stakes
- Performance bonuses for high-activity drivers
- Transparent accounting of all cooperative earnings

### Ride Tracking
- Record completed trips with fare amounts
- Associate rides with specific drivers and vehicles
- Calculate individual driver contributions

### Governance
- Members vote on cooperative policies
- Adjustable parameters for share prices and distribution ratios
- Democratic decision-making for fleet expansion

## Technical Architecture

**Data Structures:**
- Driver profiles with share counts and earnings
- Vehicle registry with specifications and status
- Ride records linking drivers, vehicles, and fares
- Revenue pool management with distribution tracking

**Key Functions:**
- Membership registration and share purchases
- Vehicle onboarding and status updates
- Ride completion and fare processing
- Revenue withdrawal for cooperative members
- Administrative controls for system parameters

## Economic Model

Drivers invest in cooperative shares which appreciate as the fleet generates revenue. Each completed ride adds to a collective pool that gets distributed during payout cycles. Higher share ownership and trip volume result in larger earnings.

## Getting Started

```bash
# Check contract syntax
clarinet check

# Run test suite
npm test

# Deploy to testnet
clarinet deployments apply -p testnet
```

## Contract Design Principles

- Simple ownership tracking without complex financial instruments
- Transparent revenue accounting accessible to all members
- Fair distribution mechanisms rewarding both investment and effort
- Administrative flexibility for cooperative governance
