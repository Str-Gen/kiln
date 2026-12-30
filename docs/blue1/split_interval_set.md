# B17 · split interval set

SplitIntervalSet stores disjoint half-open Int ranges. add preserves
every live split including touches and nested boundaries. remove drops
coverage and cuts within the deleted gap. Reversed inputs raise unchanged,
empty inputs do nothing. contains is false on absence. len counts pieces
and segments returns an independent ordered List of IntervalRange,
empty on empty. No references escape.

Use the IntervalMap sweep with joining disabled and value one.
Assignment splits both boundaries and preserves each old overlap
as a separate piece. A cursor tracks gaps yet to fill and erasure
emits only exterior pieces. For s old segments of which k meet the
range, an edit takes O(log(s+1) + k) time and O(k+1) temporary space.
Contains uses tree search in O(log(s+2)). Snapshot, copy and
destruction are O(s+1), construction, len and move O(1). No endpoint
arithmetic. Scalar output length depends on splits. Native tests
check two List models, dense coverage and a live endpoint ledger.

The linked timings predate the tree storage and describe the old O(s) rebuild.

[Boost replay and timings](references.md#b17)
