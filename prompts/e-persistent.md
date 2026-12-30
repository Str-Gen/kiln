# Blue1 numerical roadmap after E264

Continue the [persistent queue](persistent.md#blue1--24-waves) on
`astra/blue1` after the [eight numerical waves](e-numerics.md).
The [implementation index](../docs/roadmap.md) links completed reviews.
Each row keeps the four IDs in the persistent table. Check the pinned
stdlib, exports and actual Boost headers before assigning a public API.
Record overlap substitutions in the worker checkpoint.

## Wave 67 · Weighted tails

[Boost.Accumulators statistics](https://github.com/boostorg/accumulators/tree/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics)
covers weighted ranks and whole-row means. The existing
[bounded tails](../docs/streaming-tails.md) handle unit weights.
Use independent sorted records, integral mass models and exact
binary-rational boundary checks.

| ID | Contract | Check |
|---|---|---|
| E265 | Bounded weighted lower and upper cuts | Include evicted mass, ignore valid zero weights, distinguish stable ties and missing ranks. |
| E266 | Weighted mean through the selected row | Include the whole crossing weight. Verify cancellation and full-exponent products. |
| E267 | Means of associated variates | Preserve each sample's columns and arrival order across replacements. Check columnwise and relative means. |
| E268 | Coherent interpolation | Include only the requested fraction of the last row. Check exact crossings and agreement under integer expansion. |

## Wave 68 · Checked numeric conversions

[Numeric Conversion](https://github.com/boostorg/numeric_conversion/tree/d1b479f7a4aa54d8ffb93d8dc4ee0c24670210d8/include/boost/numeric/conversion)
checks bounds before casting between ordinary machine types. Kiln's
[integer destination helpers](../docs/numeric-conversion.md) and
the pinned stdlib's integral `SIMD.try_cast` leave floating
destinations open. Extend the typed error convention to IEEE
binary16, binary32 and binary64.

| ID | Contract | Check |
|---|---|---|
| E269 | Signed and unsigned integer inputs through 128 bits | Halfway neighbors and exact finite endpoints, including values rounding onto a power of two. |
| E270 | Floating inputs with direct narrowing | Test signed zeros, nonfinites and the normal/subnormal transition. Detect double rounding. |
| E271 | Compile-time exact and saturating conversions | Compare mathematical representability and endpoint clipping independently of the cast result. |
| E272 | Active SIMD conversion masks and owned span output | Cover scalar equivalence, arbitrary inactive lanes, misalignment, short tails and first-error order. |

## Wave 69 · Signed array views

[Boost.MultiArray](https://github.com/boostorg/multi_array/tree/a31951fd81aaf02530f3819681b0b79250cde79f/include/boost/multi_array)
supports nonzero bases, descending storage and signed slicing.
Extend [TensorView](../docs/multi-array.md) with an origin-preserving
wrapper. Keep the existing zero-based slice checks intact. Use
absolute offsets in the original span to compare across transformations.

| ID | Contract | Check |
|---|---|---|
| E273 | Per-axis signed bases, scalar and SIMD lookup | Verify aliases, shifted boundaries, extreme labels and padded permutations. |
| E274 | Reverse an axis with unchanged labels | Enumerate direction masks and test involution, packing and empty axes. |
| E275 | Select a subarray by start, count and signed step | Independently enumerate endpoints, unused extreme steps, negatives and unaligned tails. |
| E276 | Nest slices and fix an axis to reduce rank | Compare explicit coordinate chains, rank-two matrix aliases and origin rejection. |

## Wave 70 · Exact fixed matrices

[Boost.QVM](https://github.com/boostorg/qvm/tree/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm)
has fixed-coordinate deletion, determinant and inverse operations.
Kiln already has a [deletion view](../src/datastructures/minor_matrix.mojo),
a checked 128-bit [small determinant](../src/datastructures/small_determinant.mojo)
and a [floating inverse](../docs/e-series/small-inverse.md). Use the
integer and rational gap in this family. Support dimensions 1–8
through MatrixRead. Test full-range integers and exact identities.

| ID | Contract | Check |
|---|---|---|
| E277 | Exact scalar minor and its determinant kernel | Delete by runtime coordinates. Compare small expansions, huge products, the empty determinant and selective reads. |
| E278 | Signed cofactor and full cofactor table | Check every sign and Laplace expansion, including singular matrices. |
| E279 | Exact adjugate | Verify both matrix products against det(A) times identity, including rank-deficient cases. |
| E280 | Checked exact rational inverse | Reject exactly singular matrices and require zero rational residual on both sides. |

## Wave 71 · Histogram matching and adaptive equalization

[Boost.GIL](https://github.com/boostorg/gil/tree/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/image_processing)
provides sparse histograms, matching and adaptive equalization.
Reuse Kiln's borrowed rasters, color views and gray histogram.
Preserve the [existing equalizer](../docs/image-analysis.md) for
plain cumulative mapping. Test padded and bottom-up images at
scalar and vector widths and specify rounding independently.

| ID | Contract | Check |
|---|---|---|
| E281 | Match grayscale cumulative histograms and retain an owned intensity map | Exhaust occupied target bins, compare rational distances and choose lower ties. |
| E282 | Match RGB channels of color views | Extract canonical planes independently and retain source alpha and order. |
| E283 | Equalize a clipped histogram | Redistribute all clipped mass without exceeding the integer cap. Compare explicit counts and unclipped output. |
| E284 | Blend neighboring tile maps | Evaluate at pixel centers with incomplete edge tiles. Check constants and single-tile parity. |

## Wave 72 · Mixed partial derivatives

Use [Boost.Math forward differentiation](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/differentiation/autodiff.hpp).
Kiln's TaylorJet tracks a single direction and GradientTape gives
first derivatives. Add a fixed-dimensional second-order forward
jet with a symmetric Hessian and independent SIMD lanes.

| ID | Contract | Check |
|---|---|---|
| E285 | Coordinate and arbitrary mixed seeds, linear expressions | Unit partials, symmetric packing, finite lanes and index rejection. |
| E286 | Product and quotient rules | Dyadic polynomials, cancellation, zeros and singular denominators. |
| E287 | Composition with a twice differentiable primitive | Compare with elementary functions, Taylor restrictions and a custom policy. |
| E288 | Extract the Hessian of a scalar expression at one or more points | Analytic polynomials, symmetry, unaligned rows and every tail. |

## Wave 73 · Interval elementary functions

Build on [closed real intervals](../docs/real-intervals.md) with
outward binary64 bounds. The [Boost.Interval elementary operations](https://github.com/boostorg/interval/blob/45c33f547d458f3177131010203db93724faedfb/include/boost/numeric/interval/transc.hpp)
provide a policy-based counterpart. Derive enclosures independently
of system elementary rounding. Cover unbounded domains, empty sets
and all finite binary64 exponents.

| ID | Contract | Check |
|---|---|---|
| E289 | Natural exponential | Prove reduction bounds, test tiny inputs, overflow and subnormal transitions. |
| E290 | Natural logarithm over the positive part | Check powers of two, adjacent values around one and domain cuts. |
| E291 | Sine in radians | Certify quadrant reduction, test huge arguments and extrema. |
| E292 | Cosine in radians | Include endpoints near zero and half turns, symmetry and wrapped extrema. |

## Wave 74 · Mixed histograms

[Boost.Histogram](https://github.com/boostorg/histogram/tree/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram)
supports tuples of heterogeneous axes. Extend the [regular rank
model](../docs/multidimensional-histograms.md) to mix native
coordinates and reuse its accumulator policies. Use a tuple-key
frequency model and check both retained and lost mass.

| ID | Contract | Check |
|---|---|---|
| E293 | Typed mixed axis classification | Integer, regular, variable, category, repeated types and user-defined coordinates. |
| E294 | Dense storage with independent flow bins | Exercise every flow combination, ignored coordinates and atomic count and weight failures. |
| E295 | Slice a dimension by bin index | Check origins, unknown labels, both flow and discard modes, nested and empty windows. |
| E296 | Project onto a compile-time selection | Check type order, all and inner coverage, permutations, collisions and overflow. |

## Wave 75 · Integer text

[Boost.Charconv](https://github.com/boostorg/charconv/tree/cca644c37d2b1d39e347fbea0766d0e328d4a6f5/include/boost/charconv)
has native 128-bit overloads. Extend [bounded integer text](../docs/integer-text.md)
beyond 64 bits and share the digit kernels. Compare [BigInt](../docs/big-integer.md)
and the pinned standard library wherever the same grammar applies.
Keep all bases from 2 to 36 and preserve whole-prefix error positions.

| ID | Contract | Check |
|---|---|---|
| E297 | Signed 128-bit spelling at a runtime radix | Include the minimum, adjacent powers and upper and lower case. |
| E298 | Unsigned 128-bit spelling | Compare both halves of the word and values near the maximum. |
| E299 | Parse wide signed and unsigned prefixes | Delimiters, very long zeros, range failures, SIMD blocks and tails. |
| E300 | Bounded wide output | Sweep capacities, keep guards and require no writes on failure. |

## Wave 76 · Decimal special values

[Boost.Decimal](https://github.com/boostorg/decimal/tree/4f95b7e0dd3e5865e45b86ceec584f6391ec40e0/include/boost/decimal)
has explicit nonfinite results. Keep the existing
[finite quantity](../docs/decimal64.md) contract and provide
an extended type with the same finite precision and scales.

| ID | Contract | Check |
|---|---|---|
| E301 | Signed zeros, infinities and two NaN kinds with payloads | Round trip exact signs, scales and diagnostics through text and finite conversions. |
| E302 | Decimal classification | Include both sides of the subnormal boundary, every sign and SIMD tails. |
| E303 | Total order and partial numeric comparison | Compare cohorts, zeros, payloads and special values against an explicit sequence. |
| E304 | Propagation through arithmetic | Verify invalid combinations, quieting priority, cancellation and signs at both finite limits. |

## Wave 77 · Custom dimensions

[Boost.Units](https://github.com/boostorg/units/tree/f39b667d7803a6428d869c0087d92128b1212685/include/boost/units)
supports application-defined base dimensions and unit systems.
Keep [SI quantities](../docs/si-units.md) for the seven fixed
dimensions. Use nominal base types and exact rational scales
for independent user-defined systems.

| ID | Contract | Check |
|---|---|---|
| E305 | Dimension bases and typed exponent vectors | Reordered schemas, identity, repeated axes and nonmember probes. |
| E306 | Products, quotients and integer powers of dimensions | Compile equivalent expressions to one type. Reject incompatible bases and exponent overflow. |
| E307 | Positive scale conversions | Reduce exact ratios. Check cancellation, representability and dimension mismatch. |
| E308 | Arithmetic on mixed units | Express sums at a common scale, carry scales through products and compare against independent rational arithmetic. |

## Wave 78 · Sparse matrix transforms

Use [canonical compressed rows](../docs/sparse-matrix.md)
and [compressed vectors](../docs/sparse-vector.md) without
materializing diagonal matrices. Keep
[ordered FMA](../docs/sparse-products.md) for transposed
products. The square Jacobi preconditioner requires nonzero
pivots. General diagonals may contain holes or be empty.

| ID | Contract | Check |
|---|---|---|
| E309 | Extract any signed diagonal of a rectangular CSR matrix into a sparse vector. | Compare with dense indexing, including extreme offsets and dimensions. |
| E310 | Multiply rows by dense or sparse weights. | Compare with left multiplication by a diagonal matrix. Check empty rows and rounding to zero. |
| E311 | Multiply columns by dense or sparse weights. | Compare with right multiplication and transposition. Include large column domains. |
| E312 | Apply the transpose to one or more dense right-hand sides. | Compare with ascending-row accumulation and the materialized transpose, including signed strides and zero dimensions. |

## Wave 79 · Adaptive Rosenbrock integration

[E192](../docs/stiff-steps.md) already implements the six
linear solves, an embedded correction and maximum scaled
error after a fixed step. Reuse its tableau, checked callbacks
and single LU factorization. Extend the solver with trial
control and interpolation. Keep the
[time-derivative correction](../docs/e-series/review-wave48.md#time-as-a-state-variable)
for forced systems.

| ID | Contract | Check |
|---|---|---|
| E313 | Inspect a trial and its six solved stages before accepting the step. | Check stage equations, rejection by replacement, failed solves, copy independence and equivalence to fixed steps. |
| E314 | Per-component scaled corrections and robust root-mean-square error. | Independent scaled norms, extreme magnitudes, zero scales, dimensionality and convergence. |
| E315 | Controlled steps with bounded retries, feedback from accepted errors and a signed step proposal. | Stiff analytic solutions, exhausted retries, direction changes and floating time resolution. |
| E316 | Owned continuous extensions over successful steps. | Exact endpoints, interior convergence, derivatives, reversed time and lifetime independence. |

## Wave 80 · Orthogonal polygon overlays

`IntRect` and `IntPoint` already support union measures,
point classification and convex clipping. Build an owned
orthogonal set that can be used as input to another operation.
Use exact bounded integers, even-odd ring filling and unions
of rectangle lists. Retain regularized area and hole boundaries.
Check the pinned stdlib's half-open intervals on shared cases.

| ID | Contract | Check |
|---|---|---|
| E317 | Set construction, canonical vertical strips, point classification and union. | Exhaust tiny occupancy grids. Compare with rectangle measures and independent ring crossings. |
| E318 | Intersection and an early-exit positive-area overlap query. | Half-open intervals, corner and edge contacts, containment, distributivity and holes. |
| E319 | Ordered difference and inclusion. | Independent cell subtraction, partitions, nested cuts and proper holes. |
| E320 | Symmetric difference and discrepancy area. | Parity, cancellation, area identities and checkerboards. |

## Wave 81 · Spherical paths

Use longitude and latitude in degrees on a sphere. Treat
the dateline as one meridian. Represent each pole once.
Avoid losing the small difference from an antipode by
working in the starting point's local frame. Compare with
the pinned stdlib trigonometry and Boost.Geometry
spherical-equatorial strategies on their common domain.

| ID | Contract | Check |
|---|---|---|
| E321 | Checked coordinates, angular and scaled distance, borrowed batch with static lanes. | Cartesian chord formula, arcs of known length, dateline, poles, antipodes, malformed inputs and odd tails. |
| E322 | Initial and terminal bearing in the direction of travel. | Tangent projections, reversal and singularity policy. |
| E323 | Reusable shorter great-circle arc and fractional interpolation. | Rotation, endpoint preservation, constant speed, reversal and near-antipodal arcs. |
| E324 | Signed cross-track distance to a directed great circle and shortest distance to its finite arc. | Normal projection, interior feet, both endpoints, degenerate arcs and poles. |

## Wave 82 · Threshold tails

Use both directions at a fixed finite threshold. Count
only strict exceedances and keep the sample mass for
unconditional probabilities. Distinguish the conditional
mean, excess above or below the threshold and any fitted
model. Check against the pinned standard library's
`Span.count` and Boost.Accumulators with an explicit
threshold. Existing `TailStats` instead keeps a requested
number of extreme observations.

| ID | Contract | Check |
|---|---|---|
| E325 | Stable selection and mergeable frequency of strict threshold exceedances. | Prefix counts, aligned and offset masks, ties and transactional failures. |
| E326 | Empirical excess mean, conditional mean and population variance. | Exact rational moments, mirrored streams, merged histories and large offsets. |
| E327 | Fit generalized Pareto shape and scale by the method of moments. | Synthetic exact ratios, exponential limit, degenerate samples and scale invariance. |
| E328 | Tail probabilities, unconditional quantiles and observation return levels. | Inversion, monotonicity, bounded endpoints and extreme periods. |

## First extension · E329–E360

Prioritize reusable transforms and counters, then build
sampling, text and numerical kernels on verified primitives.
These are candidate contracts. Check the actual Boost
headers, pinned standard library and Kiln inventory again
before starting each row. Replenish by eight more rows when
four remain.

| Wave | IDs | Four operations in order | Independent check |
|---|---|---|---|
| 83 | E329–332 | Reusable complex FFT plan, inverse transform, real half-spectrum pair, linear convolution | Direct sums for prime and composite lengths, impulse responses, round trips and Parseval's identity. |
| 84 | E333–336 | Growing integer axis, regular axis, categorical axis, atomic batch growth | Ordered maps, old-bin relocation, lower and upper growth, conservation on failures. |
| 85 | E337–340 | Sample noncentral chi-square, F, beta and Student laws | Replay component draws, recover central limits, compare sample quantiles to existing CDFs. |
| 86 | E341–344 | Hexadecimal binary32 formatting, binary64 formatting, bounded writing, exact parsing | Bitwise round trips, halfway cases, signed zero, subnormals and short buffers. |
| 87 | E345–348 | Image gradients, second derivatives, Hessian response, Harris response | Direct finite differences, affine and quadratic patches, corners and border conventions. |
| 88 | E349–352 | Outward interval sinh, cosh, tanh, atan | Symmetry, interior extrema, limiting values and high-precision containment. |
| 89 | E353–356 | Affine image mapping, nearest sampling, bilinear sampling, transformed resampling | Exact lattice points, inverse maps, independent four-corner formulas and clipped borders. |
| 90 | E357–360 | Checked signed and unsigned 128-bit multiply-add, signed and unsigned rounded product division | Exact BigInt products, overwide cancellation, residual signs, minima and ties. |

## Wave 83 · Fourier transforms

Expose reusable plans for finite complex and real samples.
Use the pinned standard library's `ComplexFloat64` and
the existing radix-two kernels. Compare to Boost.Math FFTs
and to independent direct sums. Include both powers of
two and lengths with large prime factors.

| ID | Contract | Check |
|---|---|---|
| E329 | Fixed-length complex FFT with owned scratch, caller output and in-place variants. | Direct sums, Parseval, multiple calls, nonfinite and overflow rollback. |
| E330 | Normalized inverse transform on the same plan. | Direct positive-sign sums, round trips, conjugate reflection, large intermediates. |
| E331 | Real half-spectrum forward and inverse, with explicit original length. | Even and odd mirrors, DC and Nyquist constraints, full complex reconstruction. |
| E332 | Linear convolution of finite real sequences. | Independent nested sums, offset spans, empty factors, impulses and dynamic range. |

## Wave 84 · Growing histograms

Keep all previously registered cells at the same
coordinates. Report index shifts and bound dense storage.
Reuse the existing accumulator policies and support
independent frozen axis snapshots. Compare exact bins
and shifts to Boost.Histogram growth axes and to pinned
standard library dictionaries.

| ID | Contract | Check |
|---|---|---|
| E333 | Growing integer intervals and two-ended histogram storage. | Alternating prepend and append, weighted cells, checked keys and rejected growth. |
| E334 | Anchored regular bins with stable floating boundaries. | Neighboring representable values, fractional steps, collapsed edges and nonfinite rejection. |
| E335 | Categories assigned in first-seen order. | Owned labels, collisions, initial duplicates and independent copies. |
| E336 | Atomic span updates with optional parallel amounts. | Scalar replay, shifts, ordered policies, repeated bins, late errors and offsets. |

## Wave 85 · Noncentral samplers

Sample directly from caller-owned word engines. Reuse
central gamma, ratio and normal policies without an
allocated CDF table. Require central stream compatibility
and compare to analytic probabilities and to independent
Boost.Random draws.

| ID | Contract | Check |
|---|---|---|
| E337 | Noncentral chi-square and log draws. | Replay the mixture, check mean, variance and quantiles. |
| E338 | Noncentral F and log ratio draws. | Keep the original normalization and verify both tails. |
| E339 | Noncentral beta proportions and complementary shares. | Verify paired replay, extreme asymmetry and quantiles. |
| E340 | Signed noncentral Student draws. | Check normal shifts, central streams and sign probabilities. |

## Wave 86 · Hexadecimal floating point

Preserve finite IEEE encodings, including the sign
of zero, in a compact byte representation. Share
integer digit primitives. Compare exact formatting
and parsing with Boost.Charconv. Use independent
arithmetic and bit models to resolve disagreements.

| ID | Contract | Check |
|---|---|---|
| E341 | Exact binary32 string in lower or upper case. | Every exponent, all fraction positions, signed subnormals and zeros. |
| E342 | Exact binary64 string using the same API. | Extreme exponents, neighboring doubles, trailing nibbles and sign. |
| E343 | Atomic bounded writes for both types. | All short capacities, offset buffers, guards and nonfinite errors. |
| E344 | Prefix parser rounded once to the target type. | Ties, overflow, subnormals, long mantissas and exact round trips. |

## Second extension · E361–E392

Renewed at the end of wave 86, with four rows
still available. Start with reusable inference,
sparse solves and frequency-domain operations.
The next rows depend on the mixed-axis, custom
dimension and spherical work already in the tree.
Check overlaps and external coverage again before
each wave. Keep the same four-ID validation cadence
and add another eight rows by wave 94.

| Wave | IDs | Four operations in order | Independent check |
|---|---|---|---|
| 91 | E361–364 | Exact binomial lower confidence bound, upper bound, two-sided interval, one-sided and equal-tail tests | Enumerate small binomial probabilities, invert tail equations, check zero and all successes. |
| 92 | E365–368 | Lower CSR substitution, upper substitution, transposed solve, multiple right-hand sides | Reconstruct the original right-hand sides and compare with packed triangular solves, including implicit unit diagonals. |
| 93 | E369–372 | Real circular convolution, circular correlation, lag-ordered linear correlation, one-sided energy spectrum | Direct cyclic and lag sums, alternating signs, prime lengths and Parseval normalization. |
| 94 | E373–376 | Mixed histogram axis coarsening, remainder and flow handling, ordered axis permutation, same-layout checked merge | Tuple-key aggregation and exact accounting of every removed cell under order-sensitive policies. |
| 95 | E377–380 | Typed affine units, absolute conversion, difference of points, translation by a mixed-scale quantity | Exact rational models, signed offsets, representable cancellation and forbidden point addition. |
| 96 | E381–384 | Spherical Mercator forward and inverse, stereographic forward and inverse | Equator, poles, antipodal exclusion, central meridians, round trips and independent geometric formulas. |
| 97 | E385–388 | Haar analysis, synthesis, multilevel decomposition, thresholded reconstruction | Explicit sum and difference trees, odd endpoints, impulse response, exact energy on dyadic examples. |
| 98 | E389–392 | Geometric mean, harmonic mean, weighted geometric mean, weighted harmonic mean for positive streams | Exact rational reciprocals, logarithmic symmetry, replicated samples and mixed magnitudes. |

## Wave 87 · Image derivatives

Build on signed-stride grayscale views. Use increasing
x to the right and increasing y downwards. Prefer
exact integer gradients and reproducible window sums,
then evaluate floating responses. Compare zero
extension with the corresponding Boost.GIL filters.

| ID | Contract | Check |
|---|---|---|
| E345 | Owned Sobel gradient planes with three border modes. | Direct weights, separable convolution, ramps and reversed rows. |
| E346 | Horizontal, mixed and vertical second derivatives. | Reapply signed kernels, quadratic and saddle patches. |
| E347 | Determinant of a box-averaged image Hessian. | Explicit neighborhoods, complete windows and singular cases. |
| E348 | Harris response of a box-averaged structure tensor. | Edges, corners, signs and exact integer tensor sums. |

## Wave 88 · Hyperbolic intervals and arctangent

Extend the binary64 closed interval functions. Keep the
rounding mode unchanged and prove the error budget for
reduction, evaluation and outward conversion. Compare against
[Boost.Interval and Boost.Multiprecision](../docs/references.md#boostinterval-hyperbolic-functions-and-arctangent).
The pinned scalar functions provide point checks.

| ID | Contract | Independent checks |
|---|---|---|
| E349 | Odd increasing sinh with gradual underflow and overflow. | Rational Taylor sums, extreme arguments and odd symmetry. |
| E350 | Cosh with the minimum at zero. | Even series, reflected and straddling ranges. |
| E351 | Tanh with finite saturation and infinite limits. | Exact series ratio bounds and near-unit endpoints. |
| E352 | Atan using reciprocal and angular reduction. | Alternating rational sums and limiting half-pi bounds. |

## Wave 89 · Affine image sampling

C120 fixes the destination transform and rounding for
`bilinear_resize`. Add reusable affine maps and point
sampling with explicit clipping, then combine them
using a compile-time sampling policy. Check the
[Boost.GIL mapping and sampling conventions](../docs/references.md#boostgil-affine-image-sampling).

| ID | Contract | Independent checks |
|---|---|---|
| E353 | Affine image coordinates, composition, inverse and lane mapping. | Basis images, composition order, extreme determinants and cancellation. |
| E354 | Nearest grayscale byte or missing outside the footprint. | Half-pixel ties, adjacent binary64 values and negative row steps. |
| E355 | Bilinear grayscale sample with an extended edge. | Exact lattice and dyadic four-corner averages, singleton dimensions. |
| E356 | Destination-to-source resampling with an explicit background. | Flips, transposition, clipping, shears and all scalar tails. |

## Wave 90 · Wide products

Add a single final range check across multiplication
and addition or rounded division. Preserve the existing
division rules and compare against [exact products](../docs/references.md#boostint128-wide-products).

| ID | Contract | Independent checks |
|---|---|---|
| E357 | Checked signed product plus offset, scalar and lanes. | Cancellation into range, final underflow and overflow. |
| E358 | Checked unsigned product plus offset. | High products, low carries, exactly full words. |
| E359 | Rounded signed product division with residual. | Floor and ceiling candidates, signed limits, all tie rules. |
| E360 | Rounded unsigned product division with signed residual. | Quotient carry, full divisor range and exact identity. |

## Wave 91 · Exact binomial inference

Add observation-based inference to the discrete
count law. Compare with [Boost.Math](../docs/references.md#boostmath-binomial-inference)
and direct enumeration of the sampling distribution.

| ID | Contract | Independent checks |
|---|---|---|
| E361 | Lower Clopper–Pearson limit for one tail area. | Invert inclusive survival and check the all-success power. |
| E362 | Upper Clopper–Pearson limit. | Invert the inclusive CDF and check zero successes. |
| E363 | Central interval from a confidence level. | Enumerated coverage, nesting, empty data and reflection. |
| E364 | Directional and doubled smaller inclusive p-values. | Finite sums, discrete endpoints, repeated null probabilities and SIMD tails. |

## Wave 92 · Sparse triangular solves

Validate the sorted endpoints of canonical CSR rows
and retain the matrix origin for repeated solves.
Compare [Boost.uBLAS substitution](../docs/references.md#boostublas-sparse-triangular-solves)
with planted answers and the packed triangular API.

| ID | Contract | Independent checks |
|---|---|---|
| E365 | Lower solve with explicit or implicit unit pivots. | Reconstruct the RHS, validate endpoints and test owner lifetimes. |
| E366 | Upper solve with reverse substitution. | Check reverse accumulation, missing pivots and arithmetic failure. |
| E367 | Apply either transposed system without forming the transpose. | Explicit transpose, solution recovery and order-sensitive cases. |
| E368 | Solve row-major batches of independent RHS columns. | Scalar equivalence, unaligned tails, empty shapes and all policies. |

## Wave 93 · Circular transforms

Reuse the complex and real [Fourier plans](../docs/fourier-transforms.md).
Check every sign and lag independently using direct sums,
then compare with [Boost.Math](../docs/references.md#boostmath-circular-transforms).

| ID | Contract | Independent checks |
|---|---|---|
| E369 | Periodic convolution. | Direct cyclic sums, prime periods, impulses and extreme scale separation. |
| E370 | Circular cross-correlation with positive lag advancing the second input. | Direct lag sums, symmetry and wrapped shifts. |
| E371 | Linear cross-correlation in ascending lag order. | Overlap-only sums, unequal lengths, self-correlation and empty inputs. |
| E372 | One-sided energy spectrum. | Explicit DFT norms, odd and even endpoints and Parseval's identity. |

## Wave 94 · Mixed histogram transforms

Build on [mixed histograms](../docs/mixed-histogram.md)
and [Boost.Histogram](../docs/references.md#boosthistogram-mixed-transforms).
E296 already handles permutations by projecting every
dimension. E375 instead transfers the original cell
storage to the permuted result.

| ID | Contract | Independent checks |
|---|---|---|
| E373 | Group consecutive bins of one typed axis exactly. | Tuple counts, weighted cells, repeated windows and refill. |
| E374 | Keep, reject or exclude a final partial group, with explicit flow accounting. | Model every physical source coordinate, including disabled flows. |
| E375 | Consume and permute a complete table with no second cell array. | Inverse permutations, reference projection, source allocation and cycles. |
| E376 | Merge compatible tables without input mutation. | Classifier differences, noncommutative policies, checked tails and overflow. |

## Third extension · E393–E424

Renewed during wave 94. Put familiar image and
matrix operations first, then streaming summaries
and Fourier reuse. The later rows build on existing
exact rings, rational arithmetic, geographic types
and distribution contracts. Inspect the current
exports, pinned standard library and actual Boost
headers again at the start of each row. When Boost
only supplies the primitives, compare the shared
operations and keep a separate native model for
the composition. Renew by wave 102, with four rows
still queued.

| Wave | IDs | Four operations in order | Independent check |
|---|---|---|---|
| 99 | E393–396 | Grayscale opening, closing, morphological gradient, white top hat | Direct neighborhood extrema on padded images, flat fields, isolated pixels, idempotence and border conventions. |
| 100 | E397–400 | Materialize complex CSR transpose, adjoint, elementwise product, scaled addition | Dense complex arithmetic, empty rows, conjugate involution, cancellation and canonical zero removal. |
| 101 | E401–404 | Fixed-window covariance, correlation, regression slope, fitted value at a query | Recompute centered sums after every eviction, including nearly constant windows and large offsets. |
| 102 | E405–408 | Windowed real Fourier frames, overlapping frame analysis, per-frame energy, overlap-add synthesis | Direct DFT per frame, explicit coverage weights, short final frames and samples with zero window coverage. |
| 103 | E409–412 | Formal polynomial derivative, translation by a scalar, polynomial composition, simultaneous value and derivative | Coefficient expansion, Horner identities, prime-field and checked integer rings, leading cancellations. |
| 104 | E413–416 | Exact Bernoulli sequence, Bernoulli polynomial evaluation, tangent numbers, sums of powers | Rational recurrences, finite differences, odd-term zeros and direct integer power sums. |
| 105 | E417–420 | Spherical azimuthal equidistant forward and inverse, Lambert azimuthal equal-area forward and inverse | Center and antipodal cut, meridians, radial distance, area of polar disks and round trips. |
| 106 | E421–424 | Arcsine, Rayleigh, Pareto and skew-normal random variates | Reproduce deterministic input streams, endpoint rules, reflected shapes, empirical ranks and existing distribution CDFs. |

## Wave 95 · Exact affine units

Build on [custom dimensions and exact units](../docs/custom-dimensions.md).
Use [Boost.Units absolute quantities](../docs/references.md#boostunits-affine-points)
and exact rational models. Preserve the existing
separate floating SI temperature contract.

| ID | Contract | Independent checks |
|---|---|---|
| E377 | Typed points with a rational scale and signed coherent origin. | Equivalent static spellings, exact local order and rejected point addition. |
| E378 | Convert absolute coordinates of the same dimension. | Known temperature pairs, signed origins and overflow after reduction. |
| E379 | Subtract two points to obtain a displacement in the left unit. | Origin cancellation, reconstruction and extreme differences. |
| E380 | Translate a point by a mixed-scale displacement. | Round trips, signed extrema and compile-time dimension checks. |

## Wave 96 · Spherical projections

Use [spherical points](../docs/spherical-paths.md)
and [Boost.Geometry on the sphere](../docs/references.md#boostgeometry-spherical-projections).
Measure lengths in radii and angles in degrees at
the geographic interface. Test odd, offset batches
at all supported widths against the scalar maps.

| ID | Contract | Independent checks |
|---|---|---|
| E381 | Mercator about a given meridian. | Equator, dateline, poles, log tangent formula. |
| E382 | Inverse Mercator on the principal strip. | Known parallels, seam identification and round trips. |
| E383 | Stereographic about an arbitrary point. | Cartesian ray-plane intersection, antipodes and polar aspects. |
| E384 | Inverse stereographic on the finite plane. | Radius law, exact center, large finite coordinates and reconstruction. |

## Wave 97 · Haar transforms

Use [Boost.Math's order-one filter coefficients](../docs/references.md#boostmath-haar-filters)
and independent sum and difference trees. Store the
unpaired endpoint unchanged at the end of each low band.

| ID | Contract | Independent checks |
|---|---|---|
| E385 | Orthonormal pair analysis with packed bands. | Impulses, exact signs, odd lengths and energy. |
| E386 | Synthesis from packed bands. | Explicit transpose, arbitrary coefficients and cancellation. |
| E387 | Owned multilevel decomposition and inverse. | Independent levels, prefix boundaries, reconstruction and borrow safety. |
| E388 | Hard and soft detail thresholding. | Exact ties, retained low band and error energy. |

## Wave 98 · Positive stream means

Use [Boost.Accumulators means on transformed samples](../docs/references.md#boostaccumulators-positive-means).
Keep finite positive domains, atomic bulk updates,
bounded storage and independent states.

| ID | Contract | Independent checks |
|---|---|---|
| E389 | Geometric mean in the log domain. | Products, reciprocal symmetry, extreme scales and split streams. |
| E390 | Harmonic mean via scaled reciprocal sums. | Rational sums, subnormal samples and nearly constant streams. |
| E391 | Nonnegative weights on geometric means. | Integer replication, weight rescaling and zero mass. |
| E392 | Nonnegative weights on harmonic means. | Exact weighted sums and overwide weight-to-sample ratios. |

## Wave 99 · Grayscale morphology

Use [C123 extrema](../docs/image-analysis.md#c123--rectangular-erosion-and-dilation)
and [Boost.GIL](../docs/references.md#boostgil-grayscale-morphology).
The dilation paired with erosion uses a reflected window,
including for even sizes.

| ID | Contract | Independent checks |
|---|---|---|
| E393 | Rectangular opening. | Direct extrema, anti-extensivity and idempotence. |
| E394 | Rectangular closing. | Extensivity, idempotence, holes and even anchors. |
| E395 | Morphological gradient. | Clipped range, constant fields and subtraction tails. |
| E396 | White top hat. | Recover the source from opening plus residual. |
