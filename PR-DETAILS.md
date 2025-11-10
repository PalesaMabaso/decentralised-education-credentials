## Overview

This PR introduces two core smart contracts for the decentralised education credentials platform, enabling students to own and control their academic achievements while facilitating peer-to-peer learning and skill development.

## Changes

### Credential Vault Contract (`credential-vault.clar`)

A secure repository for academic credentials and professional certifications with cryptographic verification:

**Key Features:**
- **Immutable Credential Storage**: Academic records stored with cryptographic hashes for verification
- **Access Control System**: Students grant/revoke access to specific credentials for employers or institutions
- **Institution Registry**: Verified institutions can issue credentials with tracked reputation
- **Credit Transfer Support**: Cross-institutional credit transfer with acceptance tracking
- **Degree Progress Tracking**: Automated audit of student progress toward graduation requirements

**Core Functionality:**
- `register-institution`: Allows educational institutions to register on the platform
- `issue-credential`: Institutions issue verified credentials to students
- `grant-access` / `revoke-access`: Students control who can view their credentials
- `update-degree-progress`: Institutions track student progress toward degree completion
- `view-credential`: Access-controlled credential viewing with permission checks

**Data Structures:**
- Credentials with student/institution links, grades, credits, and metadata hashes
- Student credential collections (up to 100 per student)
- Institution profiles with issuance tracking
- Degree progress tracking per student-institution pair

### Skill Network Contract (`skill-network.clar`)

A peer-to-peer learning platform with reputation tracking and payment processing:

**Key Features:**
- **Mentor-Learner Matching**: Connect learners with mentors based on verified skills
- **Session Management**: Book, complete, and track educational sessions
- **Reputation System**: Average ratings and completion tracking for quality assurance
- **Payment Escrow**: Secure payment holding with automatic release after completion
- **Micro-Credentials**: Issue skill-based credentials for completed learning paths
- **Learning Outcome Validation**: Community-based assessment of learning objectives

**Core Functionality:**
- `create-profile`: Users establish presence with reputation tracking
- `register-skill`: Mentors list skills with descriptions and hourly rates
- `book-session`: Learners book sessions with automatic payment escrow
- `complete-session`: Mentors mark sessions complete
- `release-payment`: Learners release payment after satisfaction (1% platform fee)
- `rate-session`: Both parties provide ratings (1-5 scale) and feedback
- `issue-micro-credential`: Award verified micro-credentials for skill mastery
- `validate-outcome`: Mentors validate learning objectives achievement

**Data Structures:**
- User profiles with earnings, spending, and reputation metrics
- Skills registry with mentor links and performance data
- Session records with status tracking and payment management
- Ratings and feedback system
- Micro-credentials with session proof

## Technical Details

- **Language**: Clarity (Stacks blockchain)
- **Contract Lines**: 284 lines (credential-vault) + 391 lines (skill-network)
- **No External Dependencies**: Both contracts operate independently
- **Access Control**: Role-based permissions throughout
- **Data Validation**: Input validation and error handling

## Testing

Both contracts pass `clarinet check` with valid syntax and no blocking errors.

## Impact

This implementation creates a foundation for:
- Student-owned educational records with lifelong portability
- Reduced credential fraud through blockchain verification
- Streamlined admissions and hiring with instant verification
- Global peer-to-peer learning marketplace
- Alternative education pathways with micro-credentials
- Fair compensation for educational services with reputation protection

## Next Steps

- Write comprehensive test suites for both contracts
- Add additional validation logic for edge cases
- Implement front-end integration
- Deploy to testnet for real-world validation
