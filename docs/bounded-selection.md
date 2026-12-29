# Stable copies to bounded outputs

These operations borrow an input span and replace elements of initialized
output spans. Supply disjoint storage for all spans. No buffer is resized
and no references are retained. Empty input does no work and gives zero
counts. Each write copies the source value and destroys the old destination
value. Unwritten slots keep their values. Element copy, destruction and
predicate work are additional to the stated bounds.

## F209 · Partition copy

[Example](../examples/partition_copy.mojo) · [Tests](../tests/test_partition_copy.mojo)

`partition_copy(source, matches, rejects, selected)` tests items once in
source order. True routes to matches, false to rejects. Stop **before**
the first item whose own destination is full, even if the other has space.
A full buffer alone does not stop progress into the other buffer. The
returned `PartitionCounts` has `matched`, `rejected` and their sum
`consumed()`. Resume with the suffix starting at that sum and fresh
output space. A blocked item has been tested but has not been copied or
consumed. Resumption tests it again. Use a repeatable predicate if this
choice must stay the same.

At each step both written prefixes equal the corresponding subsequences
of the consumed input. Appending to one prefix preserves their order, and
the capacity check leaves both intact on failure. This gives O(1 + c)
work for c consumed items and O(1) auxiliary space, with exactly c copies
and c + 1 tests on a short return or c tests on completion. This adapts
the partition invariant of CLRS, fourth edition §7.1 to two stable
destinations. [Stable partition](sequence-rearrangement.md) instead
moves records inside one buffer. Two `std.iter.filter` traversals give
the corresponding complete output sequences for a pure predicate.

## F210 · Copy if

[Example](../examples/copy_if.mojo) · [Tests](../tests/test_copy_if.mojo)

`copy_if(source, output, selected)` copies only true items. The same
`PartitionCounts` now counts written matches and skipped rejects.
Even with zero space, skip all leading rejects. Stop just before the
first match that does not fit, or consume the entire input if no such
match exists. Resume at `counts.consumed()`. The scalar callback runs
once in input order for each consumed item and once on the blocked
match, if present. Rejects and blocked items are never copied.

For numeric data use `copy_if[width](source, output, predicate)` with a
pure [LanePredicate](sequence-rearrangement.md). Width is a power of
two from 1 through 64. Width one is the default. Each complete vector
is classified together, including any lanes after the first blocked
match in that vector. A short tail uses scalar classification. Every
true mask bit denotes one input position. Emit in increasing lane order
and write only the accepted prefix. Neither end needs extra padding or
vector alignment. Compared with [compact_masked](streaming.md), the
predicate generates its own flags. No auxiliary flag array is needed.
Work is O(1 + c) for c consumed items and fixed width. The lane path
uses O(width) temporary values, and the scalar path uses O(1).
The pinned `std.iter.filter` covers the ordered sequence of matches.

## F211 · Consume via callback

[Example](../examples/consume.mojo) · [Tests](../tests/test_consume.mojo)

`consume(source, write)` calls a sink on each borrowed element and returns
the number delivered. `consume_if(source, selected, write)` first tests
each element exactly once, calls the sink immediately for each match
and returns `PartitionCounts` for delivered and skipped elements. Empty
input produces zero counts and no callbacks. Both functions borrow the
source, including move-only elements, with no transfer or retained view.
Use the same closure across calls to accumulate state. Keep the source
stable throughout the traversal.

After each completed iteration, the sink has seen exactly the eligible
subsequence of the processed prefix, in order. A sink error propagates
before the next test or write. Effects through the throwing call remain
visible. No count is returned on failure. The default path accepts every
item at compile time. Both paths use constant scratch and O(1 + k) work
for k items visited, plus callback costs. A loop over `std.iter.filter`
gives the same subsequence for a non-throwing sink.

## F212 · Indirect reads

[Example](../examples/indirected.mojo) · [Tests](../tests/test_indirected.mojo)
· [Lifetime probe](../tests/compile_fail/indirected_escape.mojo) · [Read-only probe](../tests/compile_fail/indirected_readonly.mojo)

`indirected(owners)` borrows a contiguous span of `OwnedPointer[T]` or
`ArcPointer[T]`. Index i reads `owners[i][]` by immutable reference.
Negative indices and every index at or beyond the length raise
`ViewError.index_out_of_bounds`. Traversal advances one slot per step
and therefore preserves order, duplicates and shared identities, even
with move-only payloads. An empty view yields nothing. Copyable payloads
also work with generic `Iterable` algorithms that may request copies.

The view and its copies share the original span. Neither construction
nor traversal takes ownership, clones an owner, copies the value or
allocates a buffer. End all borrows before moving, replacing or
destroying any owner. During the borrow keep shared payloads stable
through other aliases too. The span origin bounds the lifetime of the
view, cursor and returned references. Construction, copying, indexing,
length and each iterator step cost O(1) time and space. A complete
traversal costs O(1 + n) and constant auxiliary storage.
