# ADR 0003: Filtered snapshots and opaque tokens

**Status:** Accepted; shared projection and snapshot codec implemented and tested.

Visual card backs alone do not hide card identities from clients. Definition-ordered internal IDs can also identify cards.

Build one observer-specific plain view for both modes. Include public cards, the observer's hand, hidden-zone counts, public match status and local legal actions. Assign visible cards random tokens independent of the rules RNG, definitions and deck order. Maintain tokens within one perspective; translate human actions at the authority boundary. Hidden visual nodes contain no real identity or artwork.

Offline views pass directly in memory. The codec rejects malformed/oversized snapshots and envelopes without enabling object deserialization. The session checks provider-supplied sender identity and membership, match ID, request IDs and revisions before rules. Duplicates do not reapply actions; stale requests receive rejection and current state. Resynchronization restores a complete view, with interruption after 15+15 seconds without response. Received snapshots replace views; events never reapply the transition. These paths are tested in simulation; separate real SDK processes also verify reliable targeted delivery and sender identity through local transport. Cloud relay delivery remains unverified.
