# D08 · Simultaneous replacement in MultiIndex

[Example](../../examples/bulk_replace.mojo) · [Native contracts](../../tests/test_bulk_replace.mojo)

`index.replace_many(targets, records^)` extends [MultiIndex](../multi-index.md).
Borrow a List of original primary keys and consume a List of move-only
or copyable records on every outcome. Pair them positionally. A length
mismatch raises before mutation. An empty batch succeeds. Return false
if any target is missing or repeated, any resulting primary key is
repeated, or a proposed key collides with an untouched row. Conflicts
are defined by primary equality and matching stable hashes. Secondary
keys may tie under their strict weak ordering. Key projections must be
pure and stable.

A successful replacement returns true, destroys the superseded
records and installs all replacements at the targeted rows' original
tickets, including swaps and longer key cycles. Neither length nor
ticket counter changes. Release all borrows and range cursors before
the call. No record or index changes on a reported failure. As for
single updates, allocation failure follows the native containers.

## Transaction and proof

Record the dense positions of distinct live targets, without changing
the store. Project each proposed primary key and check its uniqueness
and freedom outside the selected set. Those two conditions are exactly
uniqueness of the final primary domain. Only then detach the original
keys from both indexes. Consume replacements from the end of the List
at the corresponding saved positions. No conflicting primary remains.
A position's old ticket is unique, so (secondary,ticket) is unique too.
The existing primary capacity can hold the original population.
Reinsertion cannot reach the checked growth path, even if a tombstone
cleanup is needed. No new ticket is required. All recoverable errors
therefore precede mutation.

For k targets and n live records, expected amortized work with
well-distributed hashing is O(1+k log(n+2)), plus projection, equality,
comparison and element costs. A batch that cleans the table can add
expected O(n+1). The collision-heavy worst case for a valid-size batch
is O((n+1)²), including rebuilds. Temporary sets and positions take
O(k+1) space outside any table cleanup, which can require O(n+1).
The two temporary sets store keys, never copies of whole records.
Rows move only out of the incoming List. Empty input costs O(1).
See CLRS 4th ed., chapters 11 and 13. Scalar passes preserve unique
ownership while treating all targets as one mutation.

## Review and evidence

At four initial rows enumerate all 5⁶ ordered combinations of three
targets and three destinations, including a missing target and a free
key. Force every key into one hash bucket. Use a List of original
tickets, a pinned stdlib Set for final uniqueness and a Dict for the
point view. Compare the entire ordered traversal after every proposal.
A separate replay removes alternate rows then rotates all 50 survivors
through 50 full cycles with an exhausted ticket counter. The lifetime
test counts eight destructions across a swap, a last-record conflict
and mismatched lengths. The [external replay](horizon.md#d08) uses
ordinary index operations with explicit rollback.
