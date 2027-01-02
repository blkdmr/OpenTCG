# ADR 0002: Friendly host authority

**Status:** Superseded by [ADR 0007](0007-match-server.md). Previously: Accepted; authority/client paths implemented and tested with a simulated provider and separate real SDK processes using local transport. Cloud relay delivery remains unverified.

For friendly two-player matches, the creator will own the complete state, randomness and the same `TurnManager` used offline. Clients submit intent, not state changes. Verified provider identity maps to a logical seat before validation.

The host can inspect both hands or modify its process. This limitation is acceptable for the friendly MVP and must remain visible in user documentation. No competitive trust, persistent results, host migration or reconnection is promised. Service loss, disconnection or unexpected host change interrupts the match. Trusted dedicated servers are future work.
