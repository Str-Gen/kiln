# blue0 · C01–C64

Draft only. Read the [scope, review rules and comparison limits](README.md) first.
The reuse column names starting points. A dash means no special dependency.
Each header is an inspection candidate at the planning revision.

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
