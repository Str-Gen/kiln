# Interval sets and maps

Use [continuous intervals](continuous-intervals.md) to choose open or
closed endpoints independently on a single interval.

`IntervalSet[T]` owns a union of covered ranges. `IntervalMap[T,P]` owns a
piecewise-constant function with `P.identity()` outside its stored support.
Both use **half-open intervals `[low,high)`**. Low is included, high excluded;
equal endpoints describe an empty range. Reversed endpoints raise Error before
mutation. Touching ranges join in sets; maps join them only when values compare
equal. These types discard original record boundaries and duplicates.

Use the existing `IntervalOverlapTree` when each original record and ID must
survive. Mojo 1.1.0's `std.collections.interval` supplies single-interval
operations and an interval tree, not canonical collections implementing this
coverage/value algebra. The inspected source and Boost pins are recorded in
[references](references.md#boosticl-interval-algebra).

## Endpoint and ownership contract

T is `Copyable & Deinitable & Comparable`, with a stable total ordering through
`<`. Ordering-equivalent endpoints are treated as the same boundary; no
successor, predecessor, distance or endpoint arithmetic is required. Integer,
Float64 and owned String endpoints are tested. NaNs violate the ordering
precondition. A half-open Int interval cannot include the largest Int using an
unrepresentable successor; we never silently change that boundary convention.

All arguments are borrowed; all returned values and snapshots own independent
copies. Endpoint/value copying must provide independent value semantics. No
references, iterators or handles escape, so results survive later container
mutation or destruction. Move is O(1); copying/destruction visits stored
segments. Allocation failure follows stdlib List behavior. These structures
are not concurrent containers.

`IntervalRange[T]` exposes `low, high`; `IntervalMapEntry[T,V]` exposes
`low, high, value`. They are mutable owned snapshots, not live container views.
Container-produced records are nonempty and ordered. Direct fieldwise
construction of a record does not validate it; no public mutation method takes
such an unchecked record.

## IntervalSet[T]

| Operation | Meaning / empty behavior | Worst-case time |
|---|---|---|
| `IntervalSet[T]()` | Empty coverage | O(1) |
| `len(set)` | Stored range count, **not** number of covered points | O(1) |
| `add(low,high)` | Union one range; empty no-op; join overlapping/touching ranges | O(s+1) |
| `remove(low,high)` | Erase coverage; empty no-op; may split a range | O(s+1) |
| `contains(point)`, `point in set` | Point membership; empty set False | O(log(s+1)) |
| `covers(low,high)` | All of range covered; empty range True | O(log(s+1)) |
| `overlaps(low,high)` | Nonempty intersection; empty range False | O(log(s+1)) |
| `ranges()` | Independent ascending List of IntervalRange | O(s+1) |
| `clear()` | Destroy ranges and release capacity | O(s+1) |
| `copy()` | Independent container | O(s+1) |
| `union(other)` | New union | O(s+t+1) |
| `intersection(other)` | New common coverage | O(s+t+1) |
| `difference(other)` | New self-minus-other coverage | O(s+t+1) |
| `symmetric_difference(other)` | New coverage belonging to exactly one input | O(s+t+1) |
| `validate()` | Check nonempty, sorted, disjoint, nontouching ranges | O(s+1) |

All binary operations borrow both operands and allow `set.operation(set)`.
They do not mutate either operand. Empty operands obey ordinary set algebra.
The two range queries reject reversed ranges just like add/remove.

Example: adding `[1,3)` and `[3,7)` produces `[1,7)`; removing `[2,5)` then
produces `[1,2)` and `[5,7)`. Removing coverage does not decrement a count.

## IntervalMap[T,P=IntIntervalSum]

P implements `IntervalValuePolicy`:

- `Value: Copyable & Deinitable & Equatable`.
- `identity()` returns a two-sided identity.
- `combine(existing,incoming)` is pure, non-raising and associative.
- Value equality is an equivalence relation respected by combine and identity.
- Copies preserve values independently.

Commutativity is optional: incoming values are combined **after** existing
ones. The compiler checks signatures, not algebraic laws. Identity-valued
segments are omitted, even after cancellation; absence and an explicitly
assigned identity have the same representation. Default `IntIntervalSum`
combines by addition with identity zero. All intermediate Int sums must fit.

| Operation | Meaning / empty behavior | Worst-case time |
|---|---|---|
| `IntervalMap[T,P]()` | Identity everywhere; no stored segments | O(1) |
| `len(map)` | Canonical nonidentity segment count | O(1) |
| `add(low,high,value)` | Combine on overlaps, fill gaps, absorb identity results | O(log(s+1) + k) |
| `assign(low,high,value)` | Replace range; identity assignment erases coverage | O(log(s+1) + k) |
| `erase(low,high)` | Set range to identity, preserving values outside it | O(log(s+1) + k) |
| `get(point)` | Independent value copy, or identity outside support | O(log(s+1)) |
| `contains(point)` | Membership in nonidentity support; empty False | O(log(s+1)) |
| `segments()` | Independent ascending List of IntervalMapEntry | O(s+1) |
| `domain()` | Independent IntervalSet of all nonidentity support | O(s+1) |
| `clipped(low,high)` | New restriction to range; empty returns empty | O(log(s+1) + k) |
| `combined(other)` | New pointwise combine(self,other), preserving operand order | O(s+t+1) |
| `clear()` | Destroy segments and release capacity | O(s+1) |
| `copy()` | Independent container | O(s+1) |
| `validate()` | Check nonempty, sorted, disjoint, nonidentity, maximally joined segments | O(s+1) |

Empty-range mutations do nothing. Adding identity does nothing. Invalid range
checks happen before identity shortcuts, so reversed identity additions still
raise. Clipping rejects reversed endpoints. `combined` borrows both operands
and permits self-aliasing; combining a map with itself is generally **not** a
no-op (integer contributions double). Empty maps act as identity operands.

Example: add value 2 on `[0,4)`, then value 3 on `[2,6)`. The result is
`[0,2):2`, `[2,4):5`, `[4,6):3`. Add -5 on `[2,4)` to remove its zero-valued
support. `erase` removes domain coverage, not arithmetic subtraction.
Use negative contributions for subtraction under the default sum policy.

This is the joining, identity-absorbing subset of interval-map semantics.
Mixed open/closed bounds, retained-zero maps, boundary-preserving split maps,
and arbitrary codomain inverse/section policies are not part of this API.

## Representation, invariants and bounds

`IntervalMap` keeps its segments in a red-black tree ordered by low endpoint.
`IntervalSet` owns a sorted List of ranges. Let s,t be operand segment counts and
k the number of stored segments that meet or touch an edited or clipped range.
Bounds above assume constant-cost endpoint comparisons/copies, values, policy
operations and allocator bookkeeping. Variable-size values add actual
copy/combine/destruction work and payload memory. Container storage is O(s+1).
A map edit uses O(k+1) temporary space, a set edit O(s+1), and binary operations
use O(s+t+1) result/temporary space. Clear releases all nodes and capacity.

A map edit finds the first affected segment by descending the tree, walks the k
affected segments and builds their replacement, at most 2k+3 pieces. It reuses
the old nodes in place. Up to four missing or surplus nodes are inserted or
removed one at a time. A larger difference is handled by cutting the tree at the
range and joining the parts again, O(log(s+1) + k) in total. This is a worst-case
bound, not an amortized one.

Set ranges are sorted, nonempty and separated by strict gaps. Map segments are
sorted, nonempty, nonoverlapping and nonidentity, with no equal-valued touching
neighbors. Binary or tree search locates the last start not greater than a point, then
checks the excluded high endpoint: this proves logarithmic point lookup.

Set insertion merges sorted input with the new range; append extends the last
range whenever overlap or touching is detected. Erasure emits only the pieces
outside the requested interval. Union merges two sorted streams; intersection
advances an exhausted range; difference scans right-hand ranges while carrying
a cursor through each left-hand range. Each pointer advances monotonically;
a long right-hand range may be revisited once per left-hand range, so total
work is still O(s+t+1). Symmetric difference unions the two directed differences.

Map mutation partitions old segments into before, overlap and after pieces.
A cursor emits uncovered gaps for add/assign, while erase emits nothing there.
Appending removes identity results and coalesces touching equal values. Thus
outside values survive and each inside value receives precisely the requested
operation. Whole-map combination sweeps both ordered streams of start/end
events, consuming all events at the same boundary before emitting the next
piece. Each endpoint is consumed once, proving linear work in segment counts.

CLRS, *Introduction to Algorithms*, **fourth edition §2.3**, supplies the
sorted-merge foundation and invariant-based analysis. The interval-specific
invariants and algebra are specified here, not attributed to an exact CLRS
interval-container algorithm. Boost.ICL also uses tree-based storage. No speed
advantage over it is claimed.

## Validation and examples

- `pixi run test-interval-set`: deterministic updates against a Boolean array,
  exact canonical snapshots, all 1,024 pairs of five-point sets for all four
  binary operations, full/partial coverage queries, copies, invalid ranges,
  touching endpoints, fractional/String endpoints and integer limits.
- `pixi run test-interval-map`: deterministic updates against an integer array,
  exact canonical snapshots, all 6,561 pairs of four-point ternary maps,
  identity cancellation, assignment, erasure, clipping, self-combination,
  independent owned String values/endpoints and noncommutative policies.
- `pixi run example-interval-algebra`: availability coverage and occupancy counts.

Both test runners belong to `pixi run test`; the example belongs to
`pixi run example`. Native tests need no ignored upstream checkouts. The pinned
Boost.ICL comparison matches complete canonical segment lists as well as point
queries; [protocol and results](references.md#boosticl-interval-algebra) record
its scope. No SIMD or comparative performance claim is made.
