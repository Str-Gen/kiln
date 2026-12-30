# Sequence partitions and paths

[Source](../src/datastructures/partitions.mojo) ·
[example](../examples/partitions.mojo) ·
[tests](../tests/test_partitions.mojo) ·
[driver](../benchmarks/partitions.mojo)

Run `pixi run example-partitions` and `pixi run test-partitions`.
Use the pinned compiler with `--fp-mode contract=off`. Spans are
read-only and no borrows escape. Each list owns its indices into
the original order. Cuts are exclusive ends, including the final
length. Start at zero. Failure exposes no partial result. Empty
inputs have no cuts. Memory figures count requested payload and
omit allocator overhead.

[Timings](horizon.md#verification-method) are median ns per call
(MAD) on CPU 3, seven batches after two warmups. Alternate two
prebuilt variants. Include result allocation and destruction.
Keep whole outputs through a compiler barrier and consume the
specified score. Verify optimality before timing and measure
witness checks separately.

## C73 · Constant segments by squared error

`squared_error_partition(values,k)` returns `ErrorPartition`
with `error` and `ends`. Require k=0 for n=0 (cost zero),
otherwise 1≤k≤n. Report `invalid_count()` on mismatch.
Require n≤2⁵³ for exact binary64 counts and a representable
cut table (`table_too_large()`). Check all observations
before fitting, reporting `nonfinite_value(i)` at the first
failure. Copying an answer takes O(k) time and space. Moving
takes O(1).

For a block of m values the sum of squared deviations about c
equals the sum about the mean plus m times the squared distance
from c to the mean. Thus fit its mean. Use the optimal substructure
of CLRS, fourth edition, chapter 14. For a fixed last block the
earlier segments must be optimal for the preceding prefix.
After p segments, at least p values are consumed and at least
k−p must remain. Only lengths p through p+n−k are possible.
Use w=n−k+1 slots. For each feasible old slot i extend the new
block from p+i through p+j inclusive for j≥i. This updates slot j
of the next row. Retain the earliest start on equal computed
cost. Recover the cuts backwards from slot w−1. For the first
block only i=0 is possible. Time is O(1+n+(k−1)w²), including
linear time at k=1 and k=n. Two rows and the cut table use
16w+8kw bytes, the answer another 8k.

### Precision and checks

Use the scalar [running moments](statistics.md) update with
each block anchored at its first sample. The squared residual
sum increases by d²(m−1)/m on adding observation m at distance
d from the old mean. Evaluate d(d−d/m) to avoid an unnecessary
overflow. If the peak magnitude is below 2⁻⁴⁰⁰, multiply every
value by 2⁸⁰⁰ first. This lifts tiny differences while keeping
even a sum of 2⁵³ squared ranges within the normal upper limit.
Divide twice by that scale on return. Discard a nonfinite extension
and all longer extensions of the same block. Other cuts can still
give finite costs. Raise `cost_overflow()` only when no finite
final state remains. This minimizes computed costs. Underflow
can still round the answer to zero, and near ties or mixed scales
can change the chosen cuts compared with exact arithmetic.

Enumerate every cut pattern for all 3,279 nonempty ternary words
through length seven. Compute the integer sum s of each segment
and then Σ(mxᵢ−s)². Multiply by 420 and divide by m² exactly
since the sum contains a factor m and m divides 420. Require
the exact optimum for each k and cost within 2×10⁻¹⁴ for these
small residuals. Also test a 2⁵⁰ translation, extreme inputs,
a 10⁻³⁰⁰ difference, tie choice, nonfinite values and 65,539
singletons. On Intel the [Boost.Graph comparison](references.md#c73--squared-error-segmentation)
matched all 21,324 exact scaled costs from the returned cuts.
All corresponding Float64 errors were within the same bound.
The graph check is pending on AMD.

Time n=7,32,129,513 and k=1,4,n−2. For v=0,1 take the high
five bits from C29's recurrence at seed 20261222+17v, step once
per index i and add −16+8⌊(i mod 73)/19⌋. Check against a
separate DP using exact integer prefix numerators mΣxᵢ²−s²,
and evaluate the chosen cuts by two passes. Allow 2×10⁻¹²
times max(1,reference) for up to 513 rounded updates and sums.
Use max(2,min(4096,⌊262144/(n+(k−1)w²)⌋)) calls. Consume the
first end plus the cost scaled by 256 and truncated.

All 12 groups per CPU passed both cost checks. At n=513 the last
two cases illustrate the effect of the remaining cut positions.
For four segments w is 510. For 511 segments w is three.

| n, k | AMD plan | AMD check | Intel plan | Intel check |
|---|---:|---:|---:|---:|
| 7, 4 | 117 (0.41) | 9.34 (0.0076) | 219 (25) | 13.3 (0.055) |
| 513, 1 | 1.71e+03 (1.3) | 375 (0.47) | 2.17e+03 (0.9) | 390 (0.031) |
| 513, 4 | 6.36e+05 (2.6e+02) | 366 (0.5) | 6.82e+05 (7.4e+02) | 394 (3.5) |
| 513, 511 | 6.1e+03 (13) | 675 (0) | 6.93e+03 (25) | 694 (0.49) |

## C74 · Minimum palindrome partition

`palindrome_partition(data)` returns exclusive ends of the fewest
nonempty contiguous palindromes covering the input. Require stable
equivalence. Elements can be arbitrary values, including bytes.
No element copies or text decoding occur.

Follow Fici, Gagie, Kärkkäinen and Kempa. Cover prefixes in order and
keep the starts of all palindromes ending at the current element. Let
the gap of a start be its distance from the next smaller one. Starts
with equal gaps form O(log(n+1)) runs, since the lengths of palindromic
suffixes shrink geometrically from one gap to the next. The elements just before the
starts of a run are equal, so one comparison extends or drops the whole
run at the next element. Only the first start of a run can change gap.

A run with gap g and more than one start also occurred g elements
earlier with its last start missing. Store the best plan of each run
at the start before it. The current best is then the stored one or the
plan through the last start. As in C73, prefer fewer pieces and then
the first predecessor. The singleton ensures every prefix can be
covered and every reconstruction step removes at least one element.

At unit equality cost this takes O(1+n log(n+1)) worst-case time. Only
equality is needed, no order or hash. Store four index arrays of about
n elements and the runs, O(n) scratch, plus the cuts.

On each of the 4,095 binary words through length eleven enumerate
every cut pattern and check slices by a direct mirrored scan.
Compare exact cuts with a quadratic table on all ternary words through
length eight and on periodic, Fibonacci and random words.
Also cover strings, a tie with two optimal cuts, a long constant
run and 1,025 distinct elements. [Boost.Algorithm](references.md#c74--palindromic-slices)
checks only individual slices. On the timed fixtures verify
optimality with a separate center expansion, relaxing costs from
left to right in center order. Every predecessor piece has a
strictly earlier center. Measure checking the supplied cuts and
their mirrored pairs separately.

Both CPUs agreed with all 165,734 external slice decisions and
passed 16 timing fixtures. The plan timings describe an earlier
quadratic table, which visited 131,841 slices at n=513.

| Fixture | AMD plan | AMD check | Intel plan | Intel check |
|---|---:|---:|---:|---:|
| Random, 7 | 119 (1) | 8.67 (0.037) | 125 (1.3) | 7.73 (0.0015) |
| Random, 513 | 9.05e+04 (1.8e+02) | 310 (5) | 5.47e+04 (1.3e+02) | 330 (8) |
| Constant, 513 | 9.47e+04 (15) | 120 (0) | 8.79e+04 (1.3e+02) | 111 (1) |
| Distinct, 513 | 8.56e+04 (20) | 506 (4.5) | 5.27e+04 (26) | 572 (3.5) |

## C75 · Longest palindromic substring

`longest_palindromic_substring` returns the earliest longest
half-open interval, (0,0) on empty input. Equality must be a
stable equivalence. There are no element copies, sentinel values
or assumptions about character encoding. For bytes the positions
and palindrome units are individual bytes.

Use Manacher's algorithm in two passes reusing n integer radii.
Let m=1 for odd centers and 0 for even centers. At i a radius
r describes [i−r,i+r+m). Keep the previous palindrome [lo,hi)
with greatest right endpoint. If i<hi, reflection locates an
earlier center lo+(hi−i−m). Its radius, clipped to hi−i−m, is
valid by symmetry. A strictly smaller radius encounters the same
mismatch on reflection. Otherwise each successful comparison
extends the right boundary. Outside the window, begin at zero.
Test the bounds before indexing. The mirror index is already
computed in this pass because the previous center precedes i.
Visit centers in order, updating the answer only for strictly
longer candidates. The two parities cannot tie at a positive
length.

There is at most one failed comparison per center, and successful
extensions account for at most n positions per pass. Thus the
cost is O(1+n) time at unit equality cost and O(n) scratch.
Check every slice on 29,524 ternary words through length nine.
Also test strings and bytes containing zero, 35 and 255. Count
at most 4n comparisons on 16,384 move-only elements at periods
1, 2 and 7. The [external predicate](references.md#c75--palindrome-radii)
checks even and odd radii. Before timing verify random witnesses
by expanding each center independently. Equal elements cover the
entire span, alternating elements the largest odd prefix, and
distinct elements only the first singleton.

Both CPUs agreed with all 165,734 slice decisions. The 20 native
groups include a full-length palindrome on the constant inputs,
where checking the witness visits half the span. Checking a
short random result takes only a few comparisons.

| Fixture | AMD plan | AMD check | Intel plan | Intel check |
|---|---:|---:|---:|---:|
| Random, 7 | 38 (0.015) | 3.28 (0.0027) | 30.5 (0.048) | 3.15 (0.0015) |
| Random, 65,539 | 5.06e+05 (2.5e+02) | 15 (0) | 5.25e+05 (3.1e+03) | 10.5 (0) |
| Constant, 65,539 | 4.13e+05 (60) | 1e+04 (5.5) | 3.43e+05 (5.9e+03) | 1.26e+04 (1.8e+02) |
| Alternating, 65,539 | 3.39e+05 (2.4e+02) | 1e+04 (15) | 2.92e+05 (5.1e+03) | 1.27e+04 (1e+02) |

## C76 · Shortest forward jumps

`minimum_jump_path(limits)` considers jumps from i to any j
with 1≤j−i≤limits[i]. Validate all entries first, rejecting the
first negative one with `negative_jump(i)`, even beyond a dead
end. Return None if the last index cannot be reached or there
is no start. Otherwise return an owned list from 0 to n−1.
A singleton gives [0]. The jump count is the path length minus
one. Input storage stays unchanged.

Apply breadth-first search (CLRS, fourth edition, §20.2) to
the implicit graph. The discovered indices form a prefix. When
processing i in FIFO order, all destinations already in that
prefix have a shortest predecessor. Any new destinations form
a single consecutive extension of the prefix. Append i as
parent for each newly reached position, which also enqueues
them in increasing order. The first possible final jump gives
a shortest path by following parents back and reversing. Test
limits[i] against n−1−i before adding to avoid overflow. An
exhausted queue proves unreachability. Each vertex is appended
and processed at most once. Despite up to n(n−1)/2 edges the
total time is O(1+n) including List growth. Scratch and output
are O(n).

Exhaust all 87,381 words over {0,1,2,3} through length eight.
For nonempty words explicitly construct Kiln adjacency lists
and check distances and parents against [native BFS](graph-algorithms.md).
Also check Int.max, invalid suffixes, 65,539 entries with unit or
wide limits and independent ownership. [External BFS](references.md#c76--forward-jump-graph)
checks the same discovery order. In the driver use backward DP
for small jumps and ceiling division for uniform wide jumps.
Timed checks cover all witness edges. For a blocked path they
inspect only the empty result.

Both CPUs agreed with all 276,131 output lines across 87,444
explicit graphs. In the 20 native groups the unit case
requires one path index per input. The wide case visits
a dense implicit graph with a path of at most five vertices
for the tested lengths.

| Fixture | AMD plan | AMD check | Intel plan | Intel check |
|---|---:|---:|---:|---:|
| Random, 7 | 71.7 (0.9) | 3.75 (0.0049) | 67.9 (0.23) | 3.84 (0.0017) |
| Random, 65,539 | 3.1e+05 (2e+04) | 3.15e+03 (34) | 2.84e+05 (1.2e+03) | 3.52e+03 (7.5) |
| Unit, 65,539 | 1.6e+05 (5.8e+03) | 2.51e+04 (1.6e+02) | 1.41e+05 (2e+02) | 2.78e+05 (4.5e+04) |
| Wide, 65,539 | 5.27e+04 (2.6e+02) | 15 (0.5) | 1.56e+05 (2.3e+03) | 27 (1) |
| Blocked, 65,539 | 4.19e+04 (1.7e+02) | 15 (0) | 8.77e+04 (1.2e+03) | 22.5 (0.5) |
