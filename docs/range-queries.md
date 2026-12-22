# Lazy segment tree and static sparse table

These pure scalar Mojo 1.3.0 structures fill range-query gaps. The stdlib
collection inventory has an interval overlap tree, but no lazy range-aggregate
segment tree or idempotent sparse table. Reuse `SegmentTree` for point updates;
choose `LazySegmentTree` for range updates, or `SparseTable` for immutable data
and constant-time queries. All ranges are half-open `[start,end)`.

## LazySegmentTree[A: LazyAction]

A extends the existing Monoid contract with an Update type, identity_update(),
compose(newer,older), and apply(update,value,length). All policy operations must
be pure and non-raising; copies must be independent. Required laws:

- combine is associative with identity, preserving left-to-right order.
- compose is associative with identity_update; **older applies first**.
- Applying identity_update leaves every aggregate unchanged.
- `apply(compose(f,g),x,L) == apply(f,apply(g,x,L),L)`.
- For aggregates x,y of lengths L,R, mapping distributes:
  `apply(f,combine(x,y),L+R) == combine(apply(f,x,L),apply(f,y,R))`.
- Applying any update to the empty aggregate of length zero returns identity.

The compiler checks signatures, not these laws. Commutativity is not required.
Pending tags use Optional, so tags do not need equality and absence is distinct
from a user-supplied identity tag.

`IntAffineSum` provides integer sums with `AffineUpdate(multiplier,offset)`:
x becomes multiplier*x + offset. `(1,d)` adds, `(0,v)` assigns, `(m,0)` scales.
All intermediate Int arithmetic must be representable, including aggregate sums,
length products and composed tags, even when final leaf values happen to fit.

| Operation | Contract | Bound |
|---|---|---|
| `LazySegmentTree[A](values)` | Copies a borrowed List or immutable span, including empty | O(n+1) time/storage |
| `len(tree)` | Fixed logical length | O(1) |
| `update(start,end,change)` | Borrows change; applies to range; empty no-op | O(log(n+1)) worst-case |
| `query(start,end)` | Independent ordered aggregate; empty returns identity | O(log(n+1)) worst-case |
| `get(index)` | Independent logical leaf copy | O(log(n+1)) worst-case |
| `aggregate_all()` | Independent root copy; identity on empty | O(1) |
| `aggregate_all_ref()` | Read-only root borrow; stored identity on empty | O(1) |
| `copy()` | Copies aggregates and pending updates independently | O(n+1) |

Require `0 <= start <= end <= n`, or `0 <= index < n`. Invalid inputs raise
Error before mutation. Query/get take mutable self because they may push tags;
logical values remain unchanged. Constructor rejects unrepresentable padded
storage sizes. Allocation failure follows stdlib behavior. Owned results
survive updates and destruction. Finish using a root borrow before querying,
updating, moving or destroying the tree. Move costs O(1), destruction
O(n+1); recursive operations use O(log(n+1)) stack. Bounds assume constant-cost
values, copies, actions and allocation bookkeeping; owned variable-size values
add their actual work and payload memory.

Leaves are padded with identities to a power of two. Each node's aggregate
already includes its own pending tag; children may not. Full-cover updates map
the aggregate and compose the newer tag after the old one. Partial visits push
the tag to both children, then recurse. Updates recombine left before right.
Padding is never updated because legal ranges stop at n. Induction over this
invariant proves equivalence to applying the action to each covered leaf.
A contiguous range has at most two partially covered nodes per level, so its
canonical decomposition and propagation cost O(log(n+1)), not O(range length).
The padded tree has fewer than 4n slots for nonempty input.

## SparseTable[M: IdempotentMonoid]

`IdempotentMonoid` extends Monoid with the promise `combine(x,x)==x`.
`IntMin` and `IntMax` satisfy it. Ordinary sum and concatenation do not and
must not be used. Associativity and identity remain required; commutativity is
not necessary. User traits are promises, not compiler proofs of algebraic laws.

| Operation | Contract | Bound |
|---|---|---|
| `SparseTable[M](values)` | Independent snapshot from a List or immutable span; empty supported | O(1+n log(n+1)) build/storage |
| `len(table)` | Snapshot length | O(1) |
| `query(start,end)` | Independent ordered aggregate; empty identity | O(1) |
| `copy()` | Independent table | O(1+n log(n+1)) |

Invalid ranges raise Error without mutation. There are no updates or escaping
references. Move costs O(1), destruction O(1+n log(n+1)). Allocation/count checks
reject unrepresentable individual buffers; allocation failure follows stdlib.
Value and policy work/payload memory are additional to the listed bounds.

Row k stores aggregates of each valid length-2^k window, formed from consecutive
half-windows in row k-1. A precomputed integer floor-log table selects k for
query length L. Query combines the first and last windows of length 2^k; they
cover the range and may overlap. Writing the ordered sequence as A,B,C, the
combination is A B B C; associativity and idempotence of B remove duplication.
This also explains why commutativity is unnecessary. Precomputation has O(log n)
rows of at most n entries; queries use two lookups and one combine.

## Foundation, references and validation

CLRS fourth edition Chapter 4 (recursive decomposition) and Chapter 14 (reusing
subproblem results) supply the starting concepts. The action laws, lazy
propagation proof and overlapping sparse-table construction are specified here;
we do not attribute these exact implementations to a CLRS section.
No suitable Boost counterpart was identified for either structure, so external
comparisons are deferred. See [reference inventory](references.md#queue-adapters-and-range-queries).

`pixi run test-range-queries` checks every small range against independent scans,
deterministic range-update traces, multiple deferred updates before queries,
assignment/addition order, empty/invalid inputs, power-of-two boundaries,
independent copies and source snapshots. Additional policies exercise owned
String aggregates/tags with noncommutative concatenation, and an idempotent but
noncommutative first-nonempty operation. Scalar policies have no SIMD variant.
Examples: `pixi run example-range-updates`, `pixi run example-static-ranges`.

See [two Fenwick trees](blue1/range_fenwick.md) for checked range additions and sums.
For static associative folds without idempotence see the [disjoint sparse table](blue1/disjoint_sparse_table.md).
