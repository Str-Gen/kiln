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
singletons. [External comparison](references.md#c73--squared-error-segmentation)
is deferred.

Time n=7,32,129,513 and k=1,4,n−2. For v=0,1 take the high
five bits from C29's recurrence at seed 20261222+17v, step once
per index i and add −16+8⌊(i mod 73)/19⌋. Check against a
separate DP using exact integer prefix numerators mΣxᵢ²−s²,
and evaluate the chosen cuts by two passes. Allow 2×10⁻¹²
times max(1,reference) for up to 513 rounded updates and sums.
Use max(2,min(4096,⌊262144/(n+(k−1)w²)⌋)) calls. Consume the
first end plus the cost scaled by 256 and truncated.

All 12 AMD groups passed both cost checks. At n=513 the last
two cases illustrate the effect of the remaining cut positions.
For four segments w is 510. For 511 segments w is three.

| n, k | AMD plan | AMD check |
|---|---:|---:|
| 7, 4 | 117 (0.41) | 9.34 (0.0076) |
| 513, 1 | 1.71e+03 (1.3) | 375 (0.47) |
| 513, 4 | 6.36e+05 (2.6e+02) | 366 (0.5) |
| 513, 511 | 6.1e+03 (13) | 675 (0) |

## C74 · Minimum palindrome partition

`palindrome_partition(data)` returns exclusive ends of the fewest
nonempty contiguous palindromes covering the input. Require stable
equivalence. Elements can be arbitrary values, including bytes.
No element copies or text decoding occur.

Consider slices ending at i inclusive, processing starts j in
increasing order. A singleton always works. Longer slices require
equal endpoints and a palindromic interior. For lengths above two
the previous row's entry j+1 describes precisely that interior.
It has yet to be overwritten. For each palindromic suffix use one
plus the previous optimum ending at j−1, or one if j=0. As in
C73, keep the first minimizing predecessor. The singleton ensures
every prefix can be covered and every reconstruction step removes
at least one element. At unit equality cost the two triangular
passes take O(1+n²) time. Store n flags and two n-element index
arrays, O(n) scratch, plus the cuts.

On each of the 4,095 binary words through length eleven enumerate
every cut pattern and check slices by a direct mirrored scan.
Also cover strings, a tie with two optimal cuts, a long constant
run and 1,025 distinct elements. [Boost.Algorithm](references.md#c74--palindromic-slices)
checks only individual slices. On the timed fixtures verify
optimality with a separate center expansion, relaxing costs from
left to right in center order. Every predecessor piece has a
strictly earlier center. Measure checking the supplied cuts and
their mirrored pairs separately.

AMD agreed with all 165,734 external slice decisions and
passed 16 timing fixtures. At n=513 both planning loops visit
131,841 slices each, even for an input of equal values.

| Fixture | AMD plan | AMD check |
|---|---:|---:|
| Random, 7 | 119 (1) | 8.67 (0.037) |
| Random, 513 | 9.05e+04 (1.8e+02) | 310 (5) |
| Constant, 513 | 9.47e+04 (15) | 120 (0) |
| Distinct, 513 | 8.56e+04 (20) | 506 (4.5) |
