# Statistical resampling

[Source](../src/datastructures/resampling.mojo) ·
[example](../examples/resampling.mojo) ·
[tests](../tests/test_resampling.mojo) ·
[driver](../benchmarks/resampling.mojo)

Run `pixi run test-resampling` and `pixi run example-resampling`.
Follow the [verification protocol](horizon.md#verification-method).
Tables give median nanoseconds per call (MAD) on CPU 3 of each host,
seven batches after two warmups. Prepare fixtures and validate
results outside timing. Byte counts exclude allocator overhead.
The reference traces and native timing checksums agreed across CPUs.

## C97 · Single-pass reservoir

`Reservoir[T](k)` reserves k owned slots for a nonnegative,
representable k. `push` copies the first k observations and
then asks the caller for one independent uniform integer in
[0,i) on observation i, counting from one. Replace that slot
when the draw is below k. Zero capacity consumes no draws.
A bad draw leaves the sample and count unchanged. External
state consumed by a callback cannot be restored. Reject counts
beyond Int.max. Reset drops the sample. `take` transfers all
k items in slot order and restarts with a fresh reservation,
or fails without change on a short stream.

Every size-k subset of the first i−1 items has equal probability
by induction. A subset excluding i survives with probability
(i−k)/i. A subset including i has i−k possible predecessors,
each requiring one specific draw of probability 1/i. Hence all
subsets are equally likely after the update. Slot order is
not a uniform permutation. Expect O(1) work per push given a
constant-cost draw and element copy, with O(k) reserved storage
and at most two k-slot buffers at transfer.

The native tests enumerate all equally weighted draw leaves
through seven observations and every k, check subset counts,
and exercise rejection and String lifetimes. The pinned random
module does not expose this reservoir interface.
[Boost.Random](references.md#c97--reservoir-draws) agreed on
419,466 draws and final sample entries on both CPUs.

The reservoir had the lower median in 14 of 15 groups on AMD
and 11 of 15 on Intel. On both CPUs the
full swap model won at n=65,539 with half-size sampling.

| k at n=65,539 | AMD reservoir | AMD full | Intel reservoir | Intel full |
|---|---:|---:|---:|---:|
| 1 | 2.49e+04 (1.7e+02) | 4.37e+04 (30) | 2.61e+04 (6) | 2.16e+05 (1.4e+03) |
| 17 | 2.58e+04 (55) | 4.16e+04 (5.4e+02) | 2.67e+04 (24) | 4.93e+04 (83) |
| 32,769 | 8.04e+04 (7.2e+02) | 3.79e+04 (1.8e+02) | 9.25e+04 (3.3e+02) | 4.13e+04 (1.5e+02) |

## C98 · Exact integer alias sampling

`AliasSampler(weights)` requires nonnegative Int weights summing
to a positive representable Int T. Empty, negative, zero-total
and overflowing inputs fail before table construction. No borrows
escape. The immutable table exposes copies of its cells. To draw,
supply an independent uniform column in [0,n) and ticket in [0,T).
Each cell chooses itself below its cut and its alias otherwise.
Invalid indices or tickets raise without changing the table.
Randomness and independence are the caller's responsibility.

Initially each category i has n times its weight in tickets.
Use signed 128-bit products. Keep stacks of categories below T
and at least T. Fill one column using all the tickets of a small
category plus its deficit from a large one. Reclassify the donor.
This retires one column and exactly T tickets. The average mass
over remaining columns stays T. A donor therefore exists whenever
a small category remains. At termination all remaining masses
equal T and their self cells need no edits. Every category receives
exactly its original mass and thus probability weight/T.

O(n) setup and O(1) checked draws. Reserve 16n bytes of cells plus
16n scaled masses and two 8n work stacks on these machines. Enumerate
all column and ticket pairs for the 5,454 nonzero base-four vectors
of lengths one through six. Exercise Int.max totals separately.
[Boost.Random](references.md#c98--integer-alias-tables) agreed on
170,747 reconstructed masses on both CPUs.

On both CPUs reusing the table won all ten groups of 257 draws.
The table reports time per batch.

| Fixture | AMD build + draw | AMD reuse | Intel build + draw | Intel reuse |
|---|---:|---:|---:|---:|
| Dense 1 | 802 (0.31) | 710 (0.55) | 1.53e+03 (8.3) | 1.28e+03 (0.66) |
| Sparse 257 | 1.54e+03 (6.1) | 682 (0.31) | 1.64e+03 (8.2) | 787 (0.47) |
| Dense 65,539 | 2.13e+05 (6.1e+02) | 686 (5) | 4.97e+05 (6.4e+03) | 714 (6) |
| Sparse 65,539 | 2.18e+05 (1e+03) | 696 (5) | 4.87e+05 (3.4e+03) | 926 (3.5) |

## C99 · Bootstrap percentiles

`bootstrap_interval(data,indices,statistic,low,high)` accepts
n finite observations with n positive and B nonempty complete rows of n zero-based indices, stored
consecutively. Require B≤2⁵³ and ordered probabilities in [0,1].
A bootstrap experiment normally draws each index independently
with replacement. Supply that stream explicitly to replay it.

Check every input before calling the statistic. Reuse an n-value
borrowed list in row order. Reject a nonfinite result at its
zero-based row. The library stores no input references and cannot
undo callback effects. Each row gives one statistic with the same
multiplicity as in the draw stream. Sort these B numbers with the
pinned stable merge sort to give O(B log(B+1)) worst-case sorting.
Total work is O(B(n+log(B+1))) plus callback costs. Scratch is
O(n+B) including the sort buffer and sample.

For p interpolate between the floor and ceiling of the Float64
rank p(B−1). Return an exact stored element for integral ranks.
Opposite signs use weighted endpoints to avoid overflowing their
difference. This is the type 7 definition. Fractional ranks round
at large B. These are empirical intervals without a coverage
guarantee. The pinned math library supplies no bootstrap driver.

Check all ordered resamples for n=1…5 against independently
computed integer quartile ranks, replay, boundaries, malformed
rows, callback counts and opposite-sign extremes. The
[Boost comparison](references.md#c99--bootstrap-statistics) matched
1,285 endpoint and median triples on both CPUs.

Row reuse won 4 of 8 groups on AMD and 3 of 8 on Intel.
On both hosts materializing all rows won both
largest groups. The sort algorithms and input validation also
differ, so this does not isolate allocation costs.

| n, B | AMD row reuse | AMD full | Intel row reuse | Intel full |
|---|---:|---:|---:|---:|
| 8, 17 | 171 (0.046) | 493 (1.3) | 172 (0.4) | 486 (1.2) |
| 64, 257 | 1.8e+04 (14) | 1.59e+04 (15) | 2.1e+04 (26) | 1.61e+04 (34) |
| 8, 4097 | 1.11e+05 (85) | 8.16e+04 (5.9e+02) | 1.3e+05 (1.8e+03) | 1.23e+05 (2.5e+03) |
| 64, 4097 | 3.3e+05 (2e+02) | 3.12e+05 (1.8e+04) | 3.99e+05 (4.7e+03) | 3.61e+05 (9.4e+03) |

## C100 · Leave-one-out mean and variance

`leave_one_out` returns the mean and population variance after
omitting each zero-based index. Require 2…2⁵³ finite observations
and representable working storage. Two observations yield two
singletons of variance zero. Propagate StatisticsError on invalid
inputs or intermediate overflow. No mutation or retained references.

Use Kiln [RunningStats](statistics.md) to store the forward prefix
strictly before each element. Traverse backward, merging each
prefix with the reverse suffix strictly after that element, then
update the suffix. This visits every included observation once
per estimate through disjoint summary states. Reverse the output
to restore index order. O(n) operations, 32n bytes of prefixes
and 16n bytes of owned results. Avoid subtracting a dominant outlier
from a global sum of squares. Centering and merge order affect
rounding. Intermediate centered moments can overflow even for
a representable variance.

Recompute sums and squares in integers after subtracting known
offsets. Include constants, opposite limits and an isolated
10¹⁰⁰ outlier. The [Boost.Math comparison](references.md#c100--omission-estimates)
found 97 of 5,548 results beyond the initial absolute 10⁻¹¹
target. All were shifted means at n=1,025 differing by one
Float64 step (1/256 at 2⁴⁴). Largest unshifted mean and variance
differences against Boost were 1.16×10⁻¹⁴ and 1.71×10⁻¹³
respectively, rounded up.

An exact integer check of both CPUs' saved outputs located every
disagreement at a midpoint between adjacent representable means.
For all 1,387 shifted cases each implementation returned a nearest
value. Of 220 exact ties, Kiln chose the odd neighbor in 91 cases
and Boost in 54, including 24 where both did. Rounding the exact
mean once to nearest with ties to even would choose the other
neighbor in those cases. The running summaries accumulate rounding
error before the final shift. Do not rely on exact tie handling.

On each CPU the linear procedure had lower medians in 6 of 8 groups.
Both two-item cases favored reconstruction.

| n, shift | AMD merged | AMD rebuilt | Intel merged | Intel rebuilt |
|---|---:|---:|---:|---:|
| 2, zero | 45.2 (0.078) | 25.4 (0.02) | 41.7 (0.13) | 27.2 (0.041) |
| 257, zero | 5.79e+03 (20) | 5.2e+05 (7.3e+02) | 4.52e+03 (6) | 2.83e+05 (1.3e+02) |
| 1025, 2⁴⁴ | 2.29e+04 (19) | 8.29e+06 (1.2e+03) | 1.95e+04 (30) | 4.5e+06 (2.7e+03) |
