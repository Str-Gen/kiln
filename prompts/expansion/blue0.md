# blue0 · Boost expansion

Work only on `astra/blue0` using AMD alias `blue0` and the locked Intel host.
Read the expansion working agreement and prompts/shared.md before starting.
Run all 32 IDs in order. Wave numbers are local milestones.

## Wave 1 · Ordered data

### A01 · Stable merge

Merge two sorted spans to owned output, left before right on ties. Linear work and constant scratch beyond output.

**Verify** — Stable sort of tagged concatenation. Empty, aliased, skewed and descending runs.

[Boost.range · `range/algorithm/merge.hpp`](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/merge.hpp)

### A02 · Run compaction

Copy the first record of each adjacent equivalence class. Linear comparisons and output-sensitive space.

**Verify** — List of consecutive boundaries. Nonadjacent repeats, captured predicates and all equal.

[Boost.range · `range/algorithm/unique_copy.hpp`](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/unique_copy.hpp)

### A03 · Permutation application

Validate indices before mutation. Apply and invert a gather permutation in linear work with a visited bitmap.

**Verify** — Fresh indexed List. Long cycles, duplicates, negative indices and move-only payloads. Normalize direction.

[Boost.algorithm · `algorithm/apply_permutation.hpp`](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/apply_permutation.hpp)

### A04 · Stable partition

Separate records in place with a returned split, linear work and linear scratch. Count predicate calls and moves.

**Verify** — Two filtered Lists. Empty sides, alternating labels and tie identity.

[Boost.range · `range/algorithm/stable_partition.hpp`](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/stable_partition.hpp)

## Wave 2 · Text and delimiters

### A05 · ASCII classes and trim

Return a borrowed trimmed byte span with explicit ASCII whitespace. Linear time and constant space.

**Verify** — Independent endpoint walk. All 256 bytes, embedded zero, all whitespace and subviews. Fix the Boost locale.

[Boost.algorithm · `algorithm/string/trim.hpp`](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/trim.hpp)

### A06 · Delimiter splitting

Split on a byte set into offsets with explicit repeated-separator compression and edge empties. O(n+256+output).

**Verify** — Manual separators and StringSpan on shared text semantics. Leading and trailing runs, no hits and empty input.

[Boost.algorithm · `algorithm/string/split.hpp`](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/split.hpp)

### A07 · Escaped fields

Parse one record with explicit quote, escape and delimiter rules in linear time. Define errors and trailing empty fields.

**Verify** — Hand-built field encodings and malformed fixtures. Match escaped_list_separator grammar only, including escaped quotes.

[Boost.tokenizer · `token_functions.hpp`](https://github.com/boostorg/tokenizer/blob/743082f58e964e7cef353a9678edaae055691ca0/include/boost/token_functions.hpp)

### A08 · Literal replacement

Replace leftmost nonoverlapping byte matches in O(n+m+output) using existing KMP. Reject empty needles.

**Verify** — Naive cursor and String replacement on valid text. Overlaps, deletion, self-containing replacements and growth.

[Boost.algorithm · `algorithm/string/replace.hpp`](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/replace.hpp)

## Wave 3 · Wire and interchange

### A09 · Integer parsing

Parse signed and unsigned 32/64-bit prefixes in bases 2–36. Return consumed bytes and distinct syntax and overflow errors in linear work.

**Verify** — Small bounded enumeration and decimal stdlib conversions. Extrema, signs, suffixes and long overflow. Compare end pointers.

[Boost.charconv · `charconv/from_chars.hpp`](https://github.com/boostorg/charconv/blob/cca644c37d2b1d39e347fbea0766d0e328d4a6f5/include/boost/charconv/from_chars.hpp)

### A10 · Integer formatting

Write base 2–36 digits to caller storage in O(digits), checking capacity first. Handle the minimum signed value. Use lowercase digits.

**Verify** — Repeated division model and stdlib decimal. Exact capacity and one short. Compare successful bytes. Test failure atomicity separately.

[Boost.charconv · `charconv/to_chars.hpp`](https://github.com/boostorg/charconv/blob/cca644c37d2b1d39e347fbea0766d0e328d4a6f5/include/boost/charconv/to_chars.hpp)

### A11 · Hex codec

Encode and decode arbitrary bytes in linear work. Define alphabet, odd lengths and invalid-byte offsets. Evaluate SIMD classification.

**Verify** — Nibble lookup model. All byte pairs, mixed case, zero, invalid final characters and unaligned tails.

[Boost.algorithm · `algorithm/hex.hpp`](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/hex.hpp)

### A12 · UUID text

Parse canonical 8-4-4-4-12 text to 16 bytes and render lowercase. Fixed work, no generation or version restriction.

**Verify** — Literal wire fixtures and per-position corruption. Compare only canonical grammar and bytes, including nil.

[Boost.uuid · `uuid/string_generator.hpp`](https://github.com/boostorg/uuid/blob/c540c88833d72ef2e2ae4448471e5e5e9e7774a9/include/boost/uuid/string_generator.hpp)

## Wave 4 · Streaming summaries

### A13 · Windowed moments

Own the last W samples and report count, mean and variance. Target amortized O(1) updates and O(W) storage, accounting for rebasing.

**Verify** — Deque and two-pass recomputation after every eviction. W=1, constant, offset and alternating extremes. Match divisor and warmup.

[Boost.accumulators · `accumulators/statistics/rolling_variance.hpp`](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/rolling_variance.hpp)

### A14 · Weighted moments

Accept finite nonnegative weights. Define zero total, merge behavior and population divisor. O(1) state and update.

**Verify** — Integer replication and weighted two-pass sums. Zero weights, rescaling and uneven merges.

[Boost.accumulators · `accumulators/statistics/weighted_variance.hpp`](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/weighted_variance.hpp)

### A15 · Paired moments

Track covariance and correlation in one pass with constant state and merge. Specify undefined cases.

**Verify** — Centered paired List sums. Swapped inputs, singular data and negative correlation. Compare covariance on matched denominator.

[Boost.accumulators · `accumulators/statistics/covariance.hpp`](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/covariance.hpp)

### A16 · Streaming quantile

Implement one fixed interior probability with five markers. Constant space and update after bootstrap. Define initial outputs.

**Verify** — Sorted prefix quantiles for error measurement and independent marker traces for correctness. Ties, ramps and order sensitivity.

[Boost.accumulators · `accumulators/statistics/p_square_quantile.hpp`](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/p_square_quantile.hpp)

## Wave 5 · Sorting and search

### A17 · Byte string radix sort

Sort owned byte sequences lexicographically with explicit end markers. Bound character visits, bucket resets and scratch without recursion on prefix length.

**Verify** — Stdlib comparison sort of tagged rows. Prefix chains, empty strings, zeros and high bytes. Compare permutation separately.

[Boost.sort · `sort/spreadsort/string_sort.hpp`](https://github.com/boostorg/sort/blob/efabef7d89b81f6ce6bf84c143942d672b49dea1/include/boost/sort/spreadsort/string_sort.hpp)

### A18 · Float ordering

Sort finite Float32 values by normalized representation in linear fixed-pass work. Define signed-zero ties and reject unsupported values before mutation.

**Verify** — Stdlib sort and raw-bit multiset. Subnormals, repeated zeros, very large magnitudes and NaN rejection. Restrict Boost to common order.

[Boost.sort · `sort/spreadsort/float_sort.hpp`](https://github.com/boostorg/sort/blob/efabef7d89b81f6ce6bf84c143942d672b49dea1/include/boost/sort/spreadsort/float_sort.hpp)

### A19 · Partial sorted copy

Consume an immutable range and return at most k ordered records with O(k) storage and O(n log(k+1)+1) work for positive k. Short-circuit zero.

**Verify** — Full sort and truncate, including ties at cutoff, k above length and descending comparators.

[Boost.range · `range/algorithm/partial_sort_copy.hpp`](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/partial_sort_copy.hpp)

### A20 · Full Boyer–Moore

Add good-suffix preprocessing for reusable byte searches. Prove shift safety, preprocessing cost and search worst case. Compare against KMP and Horspool where available.

**Verify** — Naive binary enumeration. Repeated borders, periodic misses, interior offsets and last-window hits. Separate compile and reuse.

[Boost.algorithm · `algorithm/searching/boyer_moore.hpp`](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/searching/boyer_moore.hpp)

## Wave 6 · Checked arithmetic

### A21 · Checked integers

Checked add, subtract, multiply and divide for fixed 32/64-bit integers. O(1) work. Detect failure without evaluating an overflowing expression.

**Verify** — Wider arithmetic where available and independent boundary tables. Division by zero and minimum divided by −1. Match Boost promotion policy.

[Boost.safe_numerics · `safe_numerics/safe_integer.hpp`](https://github.com/boostorg/safe_numerics/blob/be8f6473d3bbb5c546b0a031a9e78f9ba91579c9/include/boost/safe_numerics/safe_integer.hpp)

### A22 · Common factors

Unsigned gcd, checked lcm and range folds. Define zero and empty identities. Prove logarithmic pair work.

**Verify** — Bounded divisor enumeration and divisibility laws. Zero, coprime pairs, common powers and overflowing products.

[Boost.integer · `integer/common_factor_rt.hpp`](https://github.com/boostorg/integer/blob/875463847808ac12696ea9f5d879b1c5b5d20918/include/boost/integer/common_factor_rt.hpp)

### A23 · Rational values

Normalize bounded signed fractions with positive denominator. Add, multiply and compare with checked intermediates. Bound reductions and document representability.

**Verify** — Small exact cross-products. Negative denominator, cancellation, zero and extrema. Restrict comparison to safe intermediate values.

[Boost.rational · `rational.hpp`](https://github.com/boostorg/rational/blob/421b19c3eaa3fc8019b435faeb02666ad929493b/include/boost/rational.hpp)

### A24 · Polynomial arithmetic

Dense low-degree-first coefficients, canonical zero, Horner evaluation and schoolbook multiplication. O(n) evaluation and O(nm) products.

**Verify** — Coefficient convolution and point evaluation on small exact inputs. Leading zeros, constant and empty representations.

[Boost.math · `math/tools/polynomial.hpp`](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/polynomial.hpp)

## Wave 7 · Numerical methods

### A25 · Linear fit

Fit intercept and slope for finite pairs with centered sums. Linear work and constant extra space. Detect singular predictors.

**Verify** — Exact lines and independent residual equations. Translation, noisy data and nearly constant x.

[Boost.math · `math/statistics/linear_regression.hpp`](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/linear_regression.hpp)

### A26 · Bracketed roots

Bisection with explicit tolerance, evaluation budget and final bracket. Bound calls by halvings with a representable-progress stop.

**Verify** — Known roots and containment invariant. Endpoint hits, no sign change, adjacent floats and large opposite endpoints.

[Boost.math · `math/tools/roots.hpp`](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/roots.hpp)

### A27 · Monotone interpolation

Build piecewise cubic Hermite coefficients in linear time. O(log n) interval lookup. Specify endpoint derivatives and extrapolation.

**Verify** — Knot equality and monotonicity checks. Flat runs, uneven spacing and duplicate abscissae. Align endpoint conventions.

[Boost.math · `math/interpolators/pchip.hpp`](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/pchip.hpp)

### A28 · Adaptive integration

Expose finite-interval quadrature with error estimate and depth and evaluation caps. Account per panel and report exhaustion.

**Verify** — Analytic polynomial and smooth integrals, narrow peaks and reversed limits. Compare actual error separately from estimates.

[Boost.math · `math/quadrature/gauss_kronrod.hpp`](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/gauss_kronrod.hpp)

## Wave 8 · Scientific arrays and structured data

### A29 · Dense multidimensional storage

Checked row-major shape, strides, indexing and borrowed rectangular subviews. O(rank) lookup. Detect shape overflow before allocation.

**Verify** — Flattened List model. Zero extents, non-square shapes and nested slices. Compare logical indices and mutation visibility.

[Boost.multi_array · `multi_array.hpp`](https://github.com/boostorg/multi_array/blob/a31951fd81aaf02530f3819681b0b79250cde79f/include/boost/multi_array.hpp)

### A30 · Sparse matrix products

Build compressed rows from triples with explicit duplicate summation. Multiply by a dense vector in O(rows+nnz). Bound sorting separately.

**Verify** — Dense matrix oracle. Empty rows, cancellation, repeated coordinates, invalid columns and rectangular shapes.

[Boost.ublas · `numeric/ublas/matrix_sparse.hpp`](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/matrix_sparse.hpp)

### A31 · Fixed-step integration

Advance a state vector with classical RK4 using reusable workspace. Four derivative evaluations per step and O(d) extra storage.

**Verify** — Constant derivatives, exponential decay and a harmonic oscillator. Compare trajectories and step-halving convergence.

[Boost.odeint · `numeric/odeint/stepper/runge_kutta4.hpp`](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/runge_kutta4.hpp)

### A32 · JSON strings

Decode a complete quoted JSON string to UTF-8 and encode a valid string. Linear work plus output. Define surrogate and error offsets. Exclude general document parsing.

**Verify** — Literal escape fixtures, control characters, invalid UTF-8 and surrogate pairs. Compare decoded bytes and normalized reparse.

[Boost.json · `json/parse.hpp`](https://github.com/boostorg/json/blob/053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a/include/boost/json/parse.hpp)
