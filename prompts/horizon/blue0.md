# blue0 · C01–C128

Draft only. Read the [scope, review rules and comparison limits](README.md) first.
The reuse column names starting points. A dash means no special dependency.
**Pure Mojo throughout.** Implement the algorithms, storage, examples, tests and
maintained benchmarks in Mojo. No Boost wrappers, foreign calls or linked C++
implementations. See the [native acceptance checks](README.md#pure-mojo-contract).
The rightmost column is for isolated external comparisons only. “Partial” covers
a subset or a model of the result. “Deferred” leaves external comparison open.

## Wave 1 · Range operations

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C01 | Rotate a mutable span around a checked pivot in O(n) with constant scratch | Compare concatenated slices for every pivot, empty spans and move-only elements | — | [range/algorithm/rotate](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/rotate.hpp) |
| C02 | Next and previous lexicographic permutations with wrap flags in O(n) | Enumerate all distinct arrangements through length seven with ties and reversed order | — | [range/algorithm/permutation](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/permutation.hpp) |
| C03 | Find first and last mismatch in two spans in O(shorter length + 1) | Compare zipped indices for equal prefixes, unequal lengths and subspans | — | [algorithm/cxx14/mismatch](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx14/mismatch.hpp) |
| C04 | Find both extrema in one pass with explicit tie indices and a comparison budget | Check first minimum and last maximum against two scans and count comparator calls | — | [algorithm/minmax_element](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/minmax_element.hpp) |

## Wave 2 · Sorted and grouped data

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C05 | Find the shortest unsorted interval whose stable sort repairs a sequence in O(n) | Try every interval on small permutations and verify minimality against full sorting | — | [algorithm/cxx11/is_sorted](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/is_sorted.hpp) |
| C06 | Sort only an index interval into its final global ranks with a scalar full-sort baseline | Compare projected ranks, partition inequalities and multiset preservation with ties | — | [algorithm/sort_subrange](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/sort_subrange.hpp) |
| C07 | Gather matching records around a pivot with stable order on each side | Model both halves with filtered Lists and check returned bounds at either end | — | [algorithm/gather](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/gather.hpp) |
| C08 | Stable in-place merge of adjacent runs with a smaller-run buffer in O(n) | Tag equal keys by origin and count allocated elements for skewed lengths | — | [range/algorithm/inplace_merge](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/inplace_merge.hpp) |

## Wave 3 · Text transformations

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C09 | ASCII case conversion in place and by copy in O(bytes) | Exhaust byte values and compare unchanged high bytes, embedded zeros and empty spans | — | [algorithm/string/case_conv](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/case_conv.hpp) |
| C10 | Join byte fields with an arbitrary separator and one checked size calculation | Compare List concatenation with empty fields, long separators and size overflow | — | [algorithm/string/join](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/join.hpp) |
| C11 | Extend KMP with a resumable chunk matcher emitting absolute offsets in O(bytes + hits) after setup | Exhaust chunk boundaries and compare concatenated find_all results on periodic inputs and empty patterns | — | [algorithm/string/find_iterator](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/find_iterator.hpp) |
| C12 | Compare ASCII prefixes and suffixes without allocating folded strings | Check all cut positions against folded copies and count inspected bytes | — | [algorithm/string/predicate](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/predicate.hpp) |

## Wave 4 · Number and record codecs

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C13 | Parse finite decimal Float64 with a consumed length and explicit out-of-range errors | Check exact powers, halfway cases and subnormals with independent integer-derived fixtures | — | [charconv/from_chars](https://github.com/boostorg/charconv/blob/cca644c37d2b1d39e347fbea0766d0e328d4a6f5/include/boost/charconv/from_chars.hpp) |
| C14 | Emit shortest round-tripping finite Float64 text with a signed-zero policy | Compare value bits after parsing and check minimal digits on a bounded decimal grid | — | [charconv/to_chars](https://github.com/boostorg/charconv/blob/cca644c37d2b1d39e347fbea0766d0e328d4a6f5/include/boost/charconv/to_chars.hpp) |
| C15 | Build a transactional record cursor over existing endian loads and stores with length-prefixed payloads | Truncate each field in mixed-width records and verify cursor and destination rollback | original 15 | [endian/conversion](https://github.com/boostorg/endian/blob/4bffdf3defc2836409e72622066a40d8396088ae/include/boost/endian/conversion.hpp) |
| C16 | Parse and emit UUID bytes in canonical binary order with version and variant inspection | Compare byte positions against all single-bit fixtures and canonical text round trips | A12 | [uuid/uuid](https://github.com/boostorg/uuid/blob/c540c88833d72ef2e2ae4448471e5e5e9e7774a9/include/boost/uuid/uuid.hpp) |

## Wave 5 · Structured data

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C17 | Validate JSON tokens with byte offsets and a configurable nesting limit in O(bytes) | Split valid and malformed fixtures at each byte and check deepest accepted input | A32 | [json/basic_parser](https://github.com/boostorg/json/blob/053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a/include/boost/json/basic_parser.hpp) |
| C18 | Build an owned JSON value tree with explicit duplicate-key and numeric policies | Compare generated trees with a native event model and check cleanup after errors | C17 | [json/parse](https://github.com/boostorg/json/blob/053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a/include/boost/json/parse.hpp) |
| C19 | Serialize values into a bounded byte sink with resumable output | Check every output capacity, escape boundaries and tree round trips against fixed fixtures | C18 | [json/serializer](https://github.com/boostorg/json/blob/053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a/include/boost/json/serializer.hpp) |
| C20 | Resolve JSON Pointer tokens through arrays and objects with precise lookup errors | Walk generated trees by stored paths including empty keys, escapes and invalid indices | C18 | [json/value](https://github.com/boostorg/json/blob/053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a/include/boost/json/value.hpp) |

## Wave 6 · URL components

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C21 | Encode and decode percent escapes for a selected character set in O(bytes) | Exhaust all bytes and truncated escape pairs, keeping literal plus distinct | — | [url/encode](https://github.com/boostorg/url/blob/3940acdb76ac3ad525aab7bb530477fa916e0ff7/include/boost/url/encode.hpp) |
| C22 | Read ordered query pairs with missing versus empty values preserved | Check repeated keys, escaped delimiters and trailing separators with byte slices | C21 | [url/parse_query](https://github.com/boostorg/url/blob/3940acdb76ac3ad525aab7bb530477fa916e0ff7/include/boost/url/parse_query.hpp) |
| C23 | Iterate encoded path segments without copying and define origin lifetime | Compare raw slices on repeated slashes, empty segments and encoded slashes | C21 | [url/parse_path](https://github.com/boostorg/url/blob/3940acdb76ac3ad525aab7bb530477fa916e0ff7/include/boost/url/parse_path.hpp) |
| C24 | Parse absolute hierarchical URI components with byte ranges and explicit grammar limits | Check component offsets and reassembly for IPv6 literals, missing ports and empty fragments | C22, C23 | [url/parse](https://github.com/boostorg/url/blob/3940acdb76ac3ad525aab7bb530477fa916e0ff7/include/boost/url/parse.hpp) |

## Wave 7 · Calendar arithmetic

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C25 | Convert bounded Gregorian dates to serial days and back in O(1) | Enumerate a full 400-year cycle using an independent month-length table | — | [date_time/gregorian/greg_date](https://github.com/boostorg/date_time/blob/6248d64ed94916e446c83a038e8c8208ebb262ee/include/boost/date_time/gregorian/greg_date.hpp) |
| C26 | Compute ISO week year, week number and weekday for supported dates | Check New Year transitions against a Thursday-based reference and 53-week years | C25 | [date_time/gregorian/greg_date](https://github.com/boostorg/date_time/blob/6248d64ed94916e446c83a038e8c8208ebb262ee/include/boost/date_time/gregorian/greg_date.hpp) |
| C27 | Shift by signed calendar months with a documented end-of-month policy | Compare repeated calendar steps and direct destination-month clipping at leap days | C25 | [date_time/gregorian/greg_duration_types](https://github.com/boostorg/date_time/blob/6248d64ed94916e446c83a038e8c8208ebb262ee/include/boost/date_time/gregorian/greg_duration_types.hpp) |
| C28 | Parse and format fixed-width calendar dates with no timezone inference | Exhaust valid month lengths and malformed separators, invalid dates and range ends | C25 | [date_time/gregorian/parsers](https://github.com/boostorg/date_time/blob/6248d64ed94916e446c83a038e8c8208ebb262ee/include/boost/date_time/gregorian/parsers.hpp) |

## Wave 8 · Descriptive statistics

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C29 | Exact sample median and median absolute deviation with a stated even-size rule | Check sorted copies, equal samples, opposite extremes and empty input | — | [math/statistics/univariate_statistics](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/univariate_statistics.hpp) |
| C30 | Compute skewness and excess kurtosis with explicit population conventions | Check small integer power sums, constant series and offset sensitivity | — | [math/statistics/univariate_statistics](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/univariate_statistics.hpp) |
| C31 | Compute lagged autocorrelation with a fixed denominator convention up to lag k in O(nk) | Compare hand-enumerated pairs on alternating, constant and impulse signals | — | [math/statistics/ljung_box](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/ljung_box.hpp) |
| C32 | Compute Spearman correlation from average ranks with explicit tie treatment and undefined states | Compare rank permutations with the no-tie formula and use Pearson on ranks for ties | — | [math/statistics/bivariate_statistics](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/bivariate_statistics.hpp) |

## Wave 9 · Distribution functions

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C33 | Normal CDF and complementary tail for finite arguments with positive scale | Check symmetry, central values and small tails against native quadrature with error estimates | — | [math/distributions/normal](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/normal.hpp) |
| C34 | Binomial CDF and survival probabilities on bounded counts | Check exact small coefficient sums, point masses and complementary tails | — | [math/distributions/binomial](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/binomial.hpp) |
| C35 | Poisson probabilities and finite count CDF with explicit underflow behavior | Compare recurrence sums with factorial fixtures and check monotonicity | — | [math/distributions/poisson](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/poisson.hpp) |
| C36 | Discrete empirical CDF and inverse rank queries after O(n log n) preparation | Compare sorted ranks and duplicate step boundaries using linear counts | — | [math/statistics/univariate_statistics](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/univariate_statistics.hpp) |

## Wave 10 · Interpolation

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C37 | Bilinear interpolation on a checked uniform grid with O(1) lookup | Verify corners, exact bilinear surfaces, degenerate shapes and domain errors | — | [math/interpolators/bilinear_uniform](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/bilinear_uniform.hpp) |
| C38 | Piecewise cubic Hermite values and derivatives from supplied slopes with O(log n) lookup | Reproduce cubics and check continuity from both sides of each knot | — | [math/interpolators/cubic_hermite](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/cubic_hermite.hpp) |
| C39 | Uniform cubic spline with explicit endpoint conditions and linear setup | Check constant and affine data, knot reproduction and sensitivity near endpoints | — | [math/interpolators/cardinal_cubic_b_spline](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/cardinal_cubic_b_spline.hpp) |
| C40 | Barycentric rational interpolation with configurable local degree | Compare small polynomial fixtures at knots and adjacent representable values | — | [math/interpolators/barycentric_rational](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/barycentric_rational.hpp) |

## Wave 11 · Integration rules

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C41 | Composite trapezoids over nonuniform samples in O(n) | Check affine exactness, reversed orientation, repeated nodes and refinement rates | — | [math/quadrature/trapezoidal](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/trapezoidal.hpp) |
| C42 | Fixed-order Gaussian quadrature with a bounded evaluation count | Verify polynomial moments through degree 2k−1 for each supported order k | — | [math/quadrature/gauss](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/gauss.hpp) |
| C43 | Double-exponential integration on finite intervals with endpoint singularities | Check square-root and logarithmic integrals and report exhaustion separately | — | [math/quadrature/tanh_sinh](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/tanh_sinh.hpp) |
| C44 | Semi-infinite integration with an evaluation limit and explicit convergence status | Check exponential tails and known divergent fixtures against bounded truncations | — | [math/quadrature/exp_sinh](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/exp_sinh.hpp) |

## Wave 12 · Dense linear algebra

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C45 | Strided matrix slices and transpose views with checked shape and alias rules | Compare mapped indices to flat Lists for empty, padded and rectangular layouts | — | [numeric/ublas/matrix_proxy](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/matrix_proxy.hpp) |
| C46 | Blocked dense matrix multiplication with scalar reference and optional SIMD | Check rectangular products, odd tails and cancellation against a triple loop | C45 | [numeric/ublas/operation_blocked](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/operation_blocked.hpp) |
| C47 | Triangular solve for lower and upper systems in O(n²) per right-hand side | Construct known solutions and check residuals, unit diagonals and singular pivots | C45 | [numeric/ublas/triangular](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/triangular.hpp) |
| C48 | Partial-pivot LU with permutation and reusable solves in O(n³) setup | Reconstruct PA and LU, check backward error and reject singular systems | C47 | [numeric/ublas/lu](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/lu.hpp) |

## Wave 13 · Sparse and structured storage

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C49 | Canonicalize coordinate triples into CSR with duplicate reduction | Compare dense accumulation and inspect row offsets on shuffled, cancelling inputs | A30 | [numeric/ublas/matrix_sparse](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/matrix_sparse.hpp) |
| C50 | Transpose CSR in O(rows + columns + entries) with sorted output columns | Check dense transpose and double transpose including empty rows and columns | C49 | [numeric/ublas/matrix_sparse](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/matrix_sparse.hpp) |
| C51 | Merge scaled sparse matrices with a stated zero-elision policy in linear input work | Compare dense sums and exact cancellation, mismatched shapes and disjoint patterns | C49 | [numeric/ublas/matrix_expression](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/matrix_expression.hpp) |
| C52 | Store banded matrices compactly and multiply in O(rows × bandwidth) | Compare dense expansion, asymmetric bands and writes outside the band | — | [numeric/ublas/banded](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/banded.hpp) |

## Wave 14 · Time stepping

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C53 | Embedded Runge–Kutta trial with a local error estimate and reusable stages | Measure convergence on exponential decay and coupled linear systems | A31 | [numeric/odeint/stepper/runge_kutta_dopri5](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/runge_kutta_dopri5.hpp) |
| C54 | Controlled step acceptance with bounded retries and rollback on rejection | Record accepted times, force rejection and compare saved state byte for byte | C53 | [numeric/odeint/stepper/controlled_runge_kutta](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/controlled_runge_kutta.hpp) |
| C55 | Dense output between accepted steps without new derivative evaluations | Check endpoint identities, interior error and derivative-call counters | C54 | [numeric/odeint/stepper/dense_output_runge_kutta](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/dense_output_runge_kutta.hpp) |
| C56 | Velocity Verlet for separable second-order systems with a fixed step | Check reversible oscillator trajectories, energy drift and acceleration reuse | — | [numeric/odeint/stepper/velocity_verlet](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/velocity_verlet.hpp) |

## Wave 15 · Streaming algorithms

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C57 | Segmented inclusive scan with reset flags and a scalar associative baseline | Enumerate flag masks and compare independent per-segment folds across vector boundaries | — | [algorithm/cxx17/inclusive_scan](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx17/inclusive_scan.hpp) |
| C58 | Fused transform and reduction over paired spans with explicit evaluation order | Compare materialized intermediates and report rounding drift for reordered sums | — | [algorithm/cxx17/transform_reduce](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx17/transform_reduce.hpp) |
| C59 | Mask compaction into a bounded output span with resumable input position | Compare filtered Lists for every small mask and insufficient output length | — | [algorithm/cxx11/copy_if](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/copy_if.hpp) |
| C60 | Byte membership search for any of a set with reusable lookup storage | Exhaust byte values and compare first positions with a nested scalar scan | — | [range/algorithm/find_first_of](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/find_first_of.hpp) |

## Wave 16 · End-to-end workloads

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C61 | Run a chunked telemetry reader from delimiter boundaries through numeric fields and moments | Compare batch parsing at every split, measure bytes per record and recovery offsets | A06, C11, C13 | [charconv/from_chars](https://github.com/boostorg/charconv/blob/cca644c37d2b1d39e347fbea0766d0e328d4a6f5/include/boost/charconv/from_chars.hpp) |
| C62 | Stream selected JSON fields without building a full tree with bounded depth scratch | Compare tree queries, skipped subtrees and peak retained bytes for large arrays | C17, C20 | [json/stream_parser](https://github.com/boostorg/json/blob/053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a/include/boost/json/stream_parser.hpp) |
| C63 | Evaluate a cubic spline over sorted query batches with a monotone cursor | Compare independent lookups, repeated knots and decreasing-input rejection | C38 | [math/interpolators/cubic_hermite](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/cubic_hermite.hpp) |
| C64 | Solve a batch of dense right-hand sides from one factorization | Check residuals against independent solves and separate setup, per-solve time and scratch | C48 | [numeric/ublas/lu](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/lu.hpp) |

## Wave 17 · Sequence dynamic programming

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C65 | Length and witness of a strictly increasing subsequence in O(n log n), with a nondecreasing option | Enumerate index subsets with equal runs and validate increasing original positions | — | Partial · [range/algorithm/lower_bound](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/lower_bound.hpp) |
| C66 | Longest common subsequence with a linear-scratch split reconstruction | Compare full-table lengths and verify both index projections for repeated symbols | — | Deferred |
| C67 | Levenshtein distance with a cutoff and banded rows | Compare unbounded tables for every small string pair and thresholds just below the answer | — | Deferred |
| C68 | Minimum edit script with deterministic ties and explicit insertion coordinates | Replay edits, validate minimal cost and check empty operands against C67 | C67 | Deferred |

## Wave 18 · Scheduling and planning

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C69 | Weighted interval scheduling with compatible endpoints and original job IDs in O(n log n) | Exhaust subsets and check total reward, touching jobs and zero-duration ties | — | Partial · [range/algorithm/upper_bound](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/upper_bound.hpp) |
| C70 | Minimum room assignment for half-open bookings using a finish-time heap | Verify conflict freedom and compare room count to peak occupancy from sorted events | — | Partial · [heap/d_ary_heap](https://github.com/boostorg/heap/blob/a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1/include/boost/heap/d_ary_heap.hpp) |
| C71 | Matrix-chain parenthesization with checked scalar cost and O(n³) work | Enumerate all small parenthesizations and reject incompatible dimensions before planning | — | Deferred |
| C72 | Minimum cost path through a rectangular grid with blocked cells and signed costs | Enumerate monotone moves and compare a row-major DAG model, including unreachable goals | — | Partial · [graph/dag_shortest_paths](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dag_shortest_paths.hpp) |

## Wave 19 · Partitioning sequences

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C73 | Split a sequence into exactly k nonempty segments minimizing squared error | Exhaust cut positions and compare exact small integer residual sums with a two-pass model | — | Deferred |
| C74 | Minimum palindrome partition with cut reconstruction in O(n²) | Check all partitions of short strings against independent mirrored scans | — | Partial · [algorithm/is_palindrome](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/is_palindrome.hpp) |
| C75 | Longest palindromic substring via odd and even radii in O(n) | Compare all slices on uniform, alternating and sentinel-like input bytes | — | Partial · [algorithm/is_palindrome](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/is_palindrome.hpp) |
| C76 | Minimum jumps to the last position in O(n) with a path witness | Compare BFS on the explicit jump graph and check overflow-safe clipping of long jumps | — | Partial · [graph/breadth_first_search](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/breadth_first_search.hpp) |

## Wave 20 · Streaming text

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C77 | Incremental strict UTF-8 validation with absolute failure offsets and bounded carry | Compare pinned Mojo decoding on complete inputs and split malformed sequences at every byte | — | [locale/utf](https://github.com/boostorg/locale/blob/699822701b1ddadb020f153a3effca2cfc3b49d3/include/boost/locale/utf.hpp) |
| C78 | Transcode UTF-8 and UTF-16 through a bounded output sink with a surrogate policy | Check known scalar sequences, isolated surrogates and destination exhaustion within pairs | C77 | [locale/encoding_utf](https://github.com/boostorg/locale/blob/699822701b1ddadb020f153a3effca2cfc3b49d3/include/boost/locale/encoding_utf.hpp) |
| C79 | Locate the kth Unicode scalar using a sampled byte-offset table | Check every lookup against a native codepoint iterator and verify malformed-input rejection | C77 | Partial · [locale/utf](https://github.com/boostorg/locale/blob/699822701b1ddadb020f153a3effca2cfc3b49d3/include/boost/locale/utf.hpp) |
| C80 | Line reader over arbitrary chunks preserving CR, LF and CRLF terminators | Compare a byte-state model at every split, including a final empty record and dangling CR | — | Deferred |

## Wave 21 · Search and replace

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C81 | Compute the Z array over generic symbols in O(n) | Compare every position against literal prefix scans with repeated periods | — | Deferred |
| C82 | Find all rotations that transform one sequence into another in linear work | Compare every physical rotation, including periodic equalities and length mismatch | C81 | Partial · [range/algorithm/rotate](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/rotate.hpp) |
| C83 | Wildcard matching with escaped literals, single symbols and stars using rolling DP | Exhaust short patterns and compare recursive expansion, adjacent stars and dangling escapes | — | Deferred |
| C84 | Apply ordered nonoverlapping text edits against original offsets with checked output size | Verify reverse-order splices, same-position insertions and rollback on invalid ranges | — | Partial · [algorithm/string/replace](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/replace.hpp) |

## Wave 22 · Record formats

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C85 | Incremental quoted CSV reader with doubled quotes and embedded newlines | Split valid and malformed rows at every byte and compare exact field and error offsets | C80 | Deferred |
| C86 | CSV writer with minimal quoting and a fixed dialect for empty fields | Compare literal golden rows and parse them through C85 with every sink size | C85 | Deferred |
| C87 | Parse bounded INI sections with explicit duplicate and whitespace rules | Check a nested Dict model and line diagnostics, comparing only the common dialect | C80 | [property_tree/ini_parser](https://github.com/boostorg/property_tree/blob/7a7b02b09d38c542ff84d10c14eafdabc21105f1/include/boost/property_tree/ini_parser.hpp) |
| C88 | Read and emit strict JSON Lines records with record-local recovery | Compare per-line parsing, malformed middle records and an unterminated final line | C18, C19, C80 | Partial · [json/parse](https://github.com/boostorg/json/blob/053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a/include/boost/json/parse.hpp) |

## Wave 23 · Ordering and selection

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C89 | Stable fixed-width signed integer radix sort with reusable scratch | Compare tagged keys against stable builtin sort and inspect byte passes on signed extremes | — | [sort/spreadsort/integer_sort](https://github.com/boostorg/sort/blob/efabef7d89b81f6ce6bf84c143942d672b49dea1/include/boost/sort/spreadsort/integer_sort.hpp) |
| C90 | Count inversions during a native merge in O(n log n) with a checked accumulator | Compare all index pairs for repeated, ascending and descending inputs | A01 | Partial · [range/algorithm/merge](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/merge.hpp) |
| C91 | Select several requested ranks in one partition tree with an explicit worst-case fallback | Compare full sorting for duplicate and out-of-order rank requests and count comparisons | — | Partial · [range/algorithm/nth_element](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/nth_element.hpp) |
| C92 | Stable k-way heap merge with cancellation in O(output log(k+1) + k) | Sort origin-tagged concatenations and verify partial consumption and empty streams | — | Partial · [heap/d_ary_heap](https://github.com/boostorg/heap/blob/a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1/include/boost/heap/d_ary_heap.hpp) |

## Wave 24 · Rolling analytics

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C93 | Sliding minimum and maximum via monotone deques in amortized O(1) per sample | Compare every window to direct scans for ties, expiring extrema and width one | — | Partial · [range/algorithm/min_element](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/min_element.hpp) |
| C94 | Exact sliding median with duplicate expiration in O(log(width+1)) per update | Compare sorted windows for even widths, coincident values and alternating extremes | — | Partial · [math/statistics/univariate_statistics](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/univariate_statistics.hpp) |
| C95 | Rolling distinct counts using a bounded frequency table | Compare rebuilt Sets on each window and verify removal of zero frequency entries | — | Partial · [unordered/unordered_flat_map](https://github.com/boostorg/unordered/blob/636164f1357cf217374313820a457c31b50fcfc7/include/boost/unordered/unordered_flat_map.hpp) |
| C96 | Time-window aggregation over monotone events with a stated inclusion boundary | Replay interval filters after repeated timestamps, large gaps and rejected late events | — | Deferred |

## Wave 25 · Statistical resampling

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C97 | Reservoir sampling without replacement from a single-pass source using supplied draws | Enumerate tiny draw trees with exact probabilities and check too-short streams | — | Partial · [random/uniform_int_distribution](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/uniform_int_distribution.hpp) |
| C98 | Weighted categorical sampler with linear alias-table setup and O(1) draws | Reconstruct mass from table entries and test zero weights and invalid totals | — | [random/discrete_distribution](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/discrete_distribution.hpp) |
| C99 | Bootstrap percentile intervals with caller-supplied sample index streams | Compare exhaustive small resamples, endpoint quantiles and deterministic replay | — | Partial · [math/statistics/univariate_statistics](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/univariate_statistics.hpp) |
| C100 | Leave-one-out estimates for mean and variance in total O(n) work | Compare n independent reconstructions on constant and offset samples | — | Partial · [math/statistics/univariate_statistics](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/univariate_statistics.hpp) |

## Wave 26 · Numerical stability

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C101 | Compensated summation with mergeable partial accumulators and explicit order | Compare exact scaled integers under severe cancellation and record absolute error | — | [math/tools/compensated_arithmetic](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/compensated_arithmetic.hpp) |
| C102 | Stable log-sum-exp and normalized exponential weights with nonfinite policies | Check translation invariance, large offsets, equal inputs and normalized mass | — | Deferred |
| C103 | Scaled vector norms with overflow-resistant accumulation | Check exact triples and extreme exponents where naive squares overflow or underflow | — | [math/tools/norms](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/norms.hpp) |
| C104 | Central finite differences with step selection, error estimate and evaluation cap | Compare analytic derivatives and error curves near cancellation and domain limits | — | [math/differentiation/finite_difference](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/differentiation/finite_difference.hpp) |

## Wave 27 · Linear systems

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C105 | Cholesky factorization with a failing-pivot index and triangular solves | Form positive definite fixtures, reconstruct factors and reject indefinite examples | C47 | Partial · [numeric/ublas/triangular](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/triangular.hpp) |
| C106 | Householder QR for tall matrices with compact reflectors and rank diagnostics | Verify orthogonality and reconstruction on nearly dependent columns without forming normal equations | — | Deferred |
| C107 | Full-column-rank least squares using QR with reusable factor storage | Check known residual projections and compare one-predictor results to A25 | C106 | Deferred |
| C108 | Tridiagonal solve in O(n) with checked pivot failure and unchanged inputs | Compare dense pivoted solves, residuals and singular leading blocks | C48 | Partial · [numeric/ublas/lu](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/lu.hpp) |

## Wave 28 · Iterative solvers

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C109 | Sparse conjugate gradient for symmetric positive definite systems with iteration limits | Compare dense solves and explicit residuals, detecting curvature breakdown | A30, C105 | Partial · [numeric/ublas/operation_sparse](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/operation_sparse.hpp) |
| C110 | Restarted GMRES with bounded basis storage and residual history | Check nonsymmetric dense fixtures, exact initial solutions and stagnation reports | A30, C106 | Partial · [numeric/ublas/operation_sparse](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/operation_sparse.hpp) |
| C111 | Jacobi preconditioning for native iterative solvers with checked zero diagonals | Compare manual diagonal scaling and report iteration changes on ill-scaled systems | C109, C110 | Partial · [numeric/ublas/matrix_sparse](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/matrix_sparse.hpp) |
| C112 | Power iteration for a dominant real eigenpair with sign-invariant stopping | Check residuals on diagonal and rotated matrices and flag ambiguous dominant magnitudes | C103 | Partial · [numeric/ublas/matrix_expression](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/matrix_expression.hpp) |

## Wave 29 · Signal processing

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C113 | Direct finite impulse response filtering with explicit initial history and streaming state | Compare padded convolution at every chunk boundary, including empty taps | — | Partial · [gil/extension/numeric/convolve](https://github.com/boostorg/gil/blob/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/extension/numeric/convolve.hpp) |
| C114 | Normalized cross-correlation over valid lags with a zero-energy policy | Compare lag-by-lag dot products, delayed impulses and constant windows | — | Deferred |
| C115 | Short-time energy and zero-crossing rate with a defined zero plateau rule | Compare direct windows, alternating signs and clipped final frames | — | Partial · [math/statistics/signal_statistics](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/signal_statistics.hpp) |
| C116 | Rational-rate resampling via a supplied polyphase filter bank | Compare explicit upsample, filter and decimate on impulses and chunked signals | C113 | Deferred |

## Wave 30 · Raster operations

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C117 | Checked strided grayscale image windows and row iteration without payload copies | Compare padded buffers and nested subviews, checking guards and lifetime restrictions | — | [gil/image_view](https://github.com/boostorg/gil/blob/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/image_view.hpp) |
| C118 | Summed-area table with checked accumulation and O(1) rectangle sums | Compare every rectangle of small grids and force accumulator overflow | C117 | Deferred |
| C119 | Separable two-dimensional convolution with selectable edge extension | Compare a direct kernel product on single-row, padded and asymmetric images | C117 | [gil/extension/numeric/convolve](https://github.com/boostorg/gil/blob/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/extension/numeric/convolve.hpp) |
| C120 | Bilinear resize with explicit pixel-center mapping and channel rounding | Check affine ramps, one-pixel axes and corner samples against direct interpolation | C37, C117 | [gil/extension/numeric/resample](https://github.com/boostorg/gil/blob/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/extension/numeric/resample.hpp) |

## Wave 31 · Image analysis

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C121 | Global histogram equalization for byte images with a constant-image convention | Compute cumulative counts independently and verify output monotonicity and range | C117 | [gil/image_processing/histogram_equalization](https://github.com/boostorg/gil/blob/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/image_processing/histogram_equalization.hpp) |
| C122 | Automatic binary threshold by maximizing between-class variance | Exhaust candidate thresholds and verify plateau tie rules and empty classes | C117 | [gil/image_processing/threshold](https://github.com/boostorg/gil/blob/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/image_processing/threshold.hpp) |
| C123 | Grayscale erosion and dilation over rectangular windows in linear pixel work | Compare naive neighborhoods at corners and verify complement duality with matched borders | C93, C117 | [gil/image_processing/morphology](https://github.com/boostorg/gil/blob/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/image_processing/morphology.hpp) |
| C124 | Squared Euclidean distance transform on a binary grid with an empty-seed policy | Compare every cell to exhaustive seed distances including tied minima | C117 | [gil/image_processing/distance_transform](https://github.com/boostorg/gil/blob/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/image_processing/distance_transform.hpp) |

## Wave 32 · Batch processing

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| C125 | External-style stable sort over caller-provided bounded runs with a memory budget | Compare full stable sort and track peak buffered records during multi-pass merging | C92 | Partial · [range/algorithm/stable_sort](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/stable_sort.hpp) |
| C126 | Streaming merge join of two ordered key sources with duplicate groups and cancellation | Compare a nested-loop relational model, output multiplicity and retained group sizes | — | Deferred |
| C127 | Grouped aggregation on sorted keys with carry across input batches | Compare Dict reductions and verify exact emission boundaries under arbitrary chunking | — | Partial · [algorithm/cxx17/reduce](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx17/reduce.hpp) |
| C128 | Incremental record differ for sorted unique keys producing insert, remove and update events | Replay events into a Dict and compare snapshots on disjoint, unchanged and conflicting data | — | Partial · [range/algorithm/set_algorithm](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/set_algorithm.hpp) |
