# Scheduling and planning

[Implementation](../src/datastructures/planning.mojo) ·
[native tests](../tests/test_planning.mojo) ·
[example](../examples/planning.mojo) ·
[driver](../benchmarks/planning.mojo)

Run `pixi run test-planning` and `pixi run example-planning`.
Inputs are read-only borrowed spans. Returned plans own zero-based
indices into the original order, valid as coordinates for that
snapshot. A copy duplicates the lists in linear time and space.
Moving a plan takes constant time. Failure exposes no partial
result. All times, rewards, dimensions and costs use signed Int.
The pinned stdlib supplies sorting, lists and heaps, with no
corresponding complete planner identified.

Use [the CPU 3 protocol](horizon.md#verification-method).
Report median ns per call (MAD) over seven batches following two
warmups. Alternate two fixtures made before timing. Include sorting,
allocation, reconstruction and result destruction in planner times.
Consume the optimum and keep the result through a compiler barrier.
Separately measure witness checks. Validate optimality outside timing.

## C69 · Weighted interval scheduling

Pass `WeightedJob(start,finish,reward)` values to
`weighted_schedule`. Check start≤finish in input order before
planning, reporting `invalid_interval(i)`. A job may follow
another if the first finishes no later than the second starts.
Instantaneous jobs can chain at the same time and can sit at
either endpoint of a longer job. An instant strictly inside a
longer job cannot be scheduled before or after it. Zero and
negative rewards need never be selected. An empty schedule
has reward zero and is returned for empty input.

Use the weighted activity-selection recurrence from CLRS,
fourth edition, §15.1. Stable-sort the original positions by
(finish,start). At equal finish this places nonempty jobs before
instants and preserves input order among identical intervals.
Every compatible set can run in this order. A solution on the
first i+1 jobs either skips job i or appends it to a solution
on the prefix ending at or before its start. Binary search for
that prefix length p among the first i finishes. Take the better
of the two rewards, preferring to skip on equality. Save p only
on selection. Walking backwards through the decisions decreases
the remaining prefix strictly. Reverse the chosen IDs once.

A best prefix is nonnegative, so signed addition cannot underflow.
If reward > Int.max−best[p], that feasible schedule proves the
optimum overflows. Return `cost_overflow()` before adding.
The pinned stable merge sort and n bound queries require
O(1+n log(n+1)) worst-case work. Order, prefix scores, links
and sort scratch take O(n) indices, plus one index per selected job.

Tests enumerate all subsets of 768 deterministic inputs of sizes
0…11 from seed 20261222. Pairwise conflicts supply a model independent
of sorting and predecessor search. Check selected IDs, exact sums,
input order, ties and integer limits. [Boost.Range](references.md#c69--predecessor-search)
checks the search step only. On the timed random fixtures use a
separate calendar DP over ticks 0…262. At each tick take the best
positive-duration completion or prior reward, then append all
profitable instant jobs at that tick. For the other families sum
positive rewards or take the best single job. Timed checks reject
repeated IDs, incompatible neighbors and incorrect totals.

Both CPUs agreed with all 139,848 job IDs and predecessor boundaries.
The 16 groups below and in the driver compare the cost of making
a plan and the cost of validating a supplied witness for feasibility
and score. Only the independent reference checks optimality.

| Fixture | AMD plan | AMD check | Intel plan | Intel check |
|---|---:|---:|---:|---:|
| Random, 7 | 175 (30) | 19.9 (0.0073) | 307 (1.1) | 50.3 (0.54) |
| Random, 16,385 | 2.13e+06 (1.5e+05) | 7.06e+03 (66) | 2.15e+06 (9e+03) | 4.28e+03 (28) |
| Touching, 16,385 | 1.14e+06 (8.3e+04) | 1.37e+04 (16) | 1.07e+06 (4.1e+03) | 1.55e+04 (6) |
| Conflicting, 16,385 | 1.07e+06 (6.2e+04) | 3.66e+03 (10) | 1.03e+06 (3.8e+03) | 1.64e+03 (3.5) |
| Instant, 16,385 | 1.54e+06 (4.2e+03) | 1.56e+04 (30) | 1.69e+06 (8.9e+03) | 1.88e+04 (28) |

## C70 · Half-open room assignment

`assign_rooms` takes `Booking(start,finish)` values. Validate
as in C69. Each nonempty [start,finish) occupies a room. Endpoints
can touch. Empty bookings use no room and get −1. An empty input
needs zero rooms. `RoomPlan.rooms` gives one entry per original
booking, with live room IDs in [0,count).

Following interval partitioning in CLRS, fourth edition, §15.1,
stable-sort nonempty bookings by start and use the pinned
`BinaryHeap` as a min-heap by reversing the comparison on
(finish,room), avoiding signed negation. Retain one latest release
per allocated room. Reuse the earliest available one, preferring
the lowest room number on a tie. If that first release exceeds
the new start, all allocated rooms are simultaneously occupied
there. The new booking forces one more in any feasible solution.
Thus each increase in count is necessary, and the final allocation
is minimal. Use O(1+n log(n+1)) time, O(n) scratch including the
heap and one result integer per input.

Tests independently sort arrivals and departures using pinned sort.
Process departures first on ties. Compare against peak occupancy
and check all same-room pairs on 1,040 inputs through 64 bookings
(seed 20261222). Also exercise empty and simultaneous intervals,
reversed endpoints, signed extremes and ownership. On the C69
fixtures [compare heap decisions](references.md#c70--room-releases)
and separately time checking one last finish per room with indices
already in start order. Setup of that checking order is excluded.

Both CPUs agreed on every room and count in the 139,848-row external
trace. Among the 16 native groups the all-empty case avoids
sorting and heap operations. Verifying its full output can take
longer than assigning the sentinel IDs.

| Fixture | AMD plan | AMD check | Intel plan | Intel check |
|---|---:|---:|---:|---:|
| Random, 7 | 108 (0.19) | 22.8 (0.0049) | 99.2 (0.35) | 20.4 (0.053) |
| Random, 16,385 | 9.95e+05 (8.9e+02) | 1.87e+04 (80) | 1.22e+06 (5.2e+03) | 2.87e+04 (1e+03) |
| Touching, 16,385 | 3.33e+05 (5.6e+02) | 1.62e+04 (1.4e+02) | 3.35e+05 (1.4e+03) | 1.47e+04 (13) |
| Conflicting, 16,385 | 3.1e+05 (3.3e+02) | 1.94e+04 (30) | 3.11e+05 (2.7e+02) | 1.9e+04 (10) |
| Empty, 16,385 | 6.74e+03 (16) | 9.55e+03 (40) | 7.56e+03 (3.2e+02) | 1.4e+04 (7.5) |

## C71 · Matrix-chain parenthesization

`matrix_chain` takes consecutive `MatrixShape(rows,cols)` values.
Check each shape and its preceding boundary in order, reporting
`negative_dimension(i)` or `incompatible_chain(i)` before any
cost computation. Zero is a legal dimension. The shapes describe
mathematical products. This operation neither allocates the
matrices nor promises that they fit in memory.

Up to 65 matrices, use matrix-chain multiplication from CLRS, fourth
edition, §14.2. Let D be the dimensions, so operand i is Dᵢ×Dᵢ₊₁. For the half-open
chain [i,j) with final split k, the two subproducts have outer
dimensions Dᵢ,Dⱼ and shared dimension Dₖ. Their conventional
multiplication adds DᵢDₖDⱼ scalar multiplications. Replacing either
subplan with a cheaper one preserves these dimensions and reduces
the cost. Start with zero on single matrices and minimize over
all splits in increasing length, preferring the smallest k on
ties. Empty and single chains require no products. This work is
bounded by a constant because the length is.

### Longer chains

Above 65 matrices, partition a polygon as in Hu and Shing, *Computation
of Matrix Chain Products*, [part II](https://doi.org/10.1137/0213017),
SIAM J. Comput. 13(2), 228–251, 1984. Schwartz and Weiss
[repaired a proof](https://doi.org/10.1137/18M1195401) of that work in
2019. The plan is deterministic and has minimum cost, but which of
several optimal plans is returned is not promised.

The n+1 dimensions are the vertices of a polygon. A plan is a
triangulation, and a triangle costs the product of its vertices. Rotate
the first smallest vertex to the front. One stack sweep finds the
fewer than n diagonals whose inner vertices all exceed both ends. They
are nested or disjoint. Some optimal triangulation consists of a subset
of them and a fan from the smallest vertex of each remaining region.

Visit the diagonals from inside out. For a region below a diagonal let
w be its perimeter products minus the product of the diagonal, and c the
cost of its fan. The region is worth cutting off exactly while the
smallest vertex outside weighs more than c/w. A leftist heap holds the
kept diagonals below by that ratio. Drop those at or above the smaller end
of the new diagonal and give their w back to the region. Join those whose
ratio is at least the new one, since they are kept or dropped together.
Finally drop those at or above the smallest vertex of all.

Cut the kept regions off from inside out and fan each. Every vertex is
cut off once, giving n−1 triangles. A triangle on boundaries i<k<j is the
product [i,j) split at k. Sorting by increasing j and then decreasing i
is postorder, since a left operand stops earlier and a right one starts
later. Each diagonal enters and leaves a heap at most once and is melded
at most once more, so everything takes O(n log n) time and O(n) space.
Only melding recurses, to logarithmic depth.

Any zero dimension makes the optimum zero. Then multiply everything
towards the first zero. Otherwise each polygon side lies in one triangle,
and each triangle has at most two sides, so the optimum is at least half
the sum of side products. Report `cost_overflow()` when that sum exceeds
2·Int.max. Below it a smaller end is at most 2³², every w at most 2⁶⁴ and
every c at most 2⁹⁶. Ratios are compared exactly by 256-bit products and
the final cost is summed in 128 bits, so the error means exactly that the
optimum does not fit.

### Shared bounds

In the table use −1 internally for an unrepresentable cost. Subcosts and all
increments are nonnegative, so discarding an overflowing alternative
cannot hide a representable optimum. Test available headroom
before adding. A zero factor contributes zero even if multiplying
the other factors would overflow. Otherwise compare with successive
integer quotients of the remaining headroom before multiplying.
Report `cost_overflow()` only for an unrepresentable optimum.
The two n² Int arrays occupy at most 67,600 bytes on the test hosts.
No chain length raises `table_too_large()` any more.

Collect the chosen splits iteratively in root, right, left order.
Reversing the list gives executable postorder. Each `ChainProduct`
combines adjacent live ranges [first,split) and [split,stop). The
n−1 records for a nonempty chain encode the full parenthesization.
Worst-case time is O(1+n log(n+1)) and space O(1+n) over all lengths.

Tests enumerate all parenthesizations for the 508 dimension
vectors over {1,3} with 1…7 operands. Replay every product on live
ranges. Also check the CLRS example (15,125), the exact signed
limit, overflowing alternatives, zero dimensions and a 65-way
chain of equal squares. On Intel [Boost.Graph paths over
boundary subsets](references.md#c71--matrix-chain-costs) agreed
with replayed costs on 9,837 dimension vectors including zeros.
That comparison is pending on AMD.

Compare the polygon partition with an independent cubic recurrence in
128-bit arithmetic and replay every product. Take all vectors of 4…7
dimensions over {0,1,2,3,5}, {1,2,3,4,7} and {6,7,8,9,10}, all of ten over
{2,3,4}, 6,000 seeded vectors up to 40 dimensions with ties, zigzags and
slow walks, and chains of 64…151 matrices including equal, monotone,
unimodal and alternating ones. Also check optima on both sides of Int.max
and 100,000 matrices with linearly nested diagonals.

Time 2,7,32,129 matrices for max(2,min(4096,⌊1048576/n³⌋))
calls. A separate memoized top-down model checks costs outside
timing. For variants v=0,1 take the high six bits plus one from
C69's generator for each successive dimension, or set every
dimension to 16+v, or alternate 64+v and 1.

All 12 groups per CPU passed cost and replay checks. At n=129
the planner evaluated 357,760 possible splits and the checker
replayed only the 128 chosen products. The timings at 129 describe the
table that the polygon partition has replaced for this length.

| Fixture | AMD plan | AMD check | Intel plan | Intel check |
|---|---:|---:|---:|---:|
| Random, 2 | 69.5 (0.44) | 32.1 (0.085) | 71.4 (0.39) | 26.9 (0.057) |
| Random, 129 | 1.87e+06 (5.3e+02) | 396 (0) | 2.21e+06 (3.1e+03) | 462 (10) |
| Square, 129 | 1.37e+06 (3.9e+02) | 366 (0) | 1.73e+06 (2.7e+03) | 451 (8.5) |
| Alternating, 129 | 1.37e+06 (2.2e+02) | 390 (0) | 1.72e+06 (3.2e+03) | 451 (2.5) |

## C72 · Signed monotone grid paths

`minimum_grid_path(costs,blocked,rows,cols)` accepts matching
row-major arrays. Reject negative dimensions, a size product that
does not fit or different lengths with `invalid_grid()`. Empty
axes and unreachable targets return None. Start in the top left,
move right or down, and pay each visited cell's cost exactly once,
including both endpoints. Blocked cells cannot be used. The result
owns the minimum cost and row-major indices along one path.

Apply shortest paths in a DAG (CLRS, fourth edition, §22.2) with
row-major topological order. Immediately before a cell, its column
slot holds the cost from above when reachable and the preceding
slot holds the cost from the left when reachable. Store one byte
per cell for absence, arrival direction or origin. Read a cost
only for a reachable predecessor. Select the lower cost, preferring
above on equality. Adding a common destination weight preserves
this order even with negative costs. Each parent step reduces a
coordinate, so reversing the recovered list yields a valid path.

With N=rows×cols a simple path uses at most N≤Int.max cells.
On these 64-bit hosts each weight has magnitude ≤2⁶³, so every
partial sum fits signed 128-bit arithmetic. Only narrow the final
optimum. Report `cost_overflow()` for an unrepresentable answer.
A large intermediate value can therefore be cancelled later.
Time is O(1+N), scratch N+16cols payload bytes on a nonempty
search, output rows+cols−1 indices on success.

For every shape through 4×4 with at most twelve cells enumerate
every blockage mask (9,418 layouts). Use signed weights from
seed 20261222. Enumerate move strings and relax a separate
full forward table. Check every successful path and recompute
its score. Additional cases include overflow, cancellation, a
blocked exit, zero axes and ties. [Boost.Graph](references.md#c72--grid-distances)
compares distances. Verify timed paths and optimality before
timing. The timed check traverses a supplied witness, using just
the empty-result branch for an unreachable target.

Both CPUs agreed with all 9,466 Boost.Graph distances and
reachability indicators. The 16 native groups include the
fully blocking wall, where no path needs reconstruction.
At 257×260 the parent and cost arrays require 70,980 bytes.
A successful path has 516 entries, another 4,128 bytes.

| Fixture | AMD plan | AMD check | Intel plan | Intel check |
|---|---:|---:|---:|---:|
| Open, 3×6 | 81.1 (0.23) | 15.7 (0.024) | 190 (1) | 36.8 (0.035) |
| Open, 257×260 | 3e+05 (4.5e+02) | 766 (4.5) | 7.36e+05 (2.3e+03) | 1.74e+03 (20) |
| Mixed, 257×260 | 2.39e+05 (9.3e+02) | 726 (0.5) | 5.28e+05 (2.1e+03) | 1.63e+03 (5) |
| Wall, 257×260 | 1.72e+05 (6.1e+02) | 10 (0) | 4.46e+05 (2.4e+03) | 16.5 (0) |
| Ties, 257×260 | 1.18e+05 (2.7e+02) | 866 (5) | 3.05e+05 (3.1e+02) | 1.63e+03 (24) |
