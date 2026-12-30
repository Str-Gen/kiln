# Native Mojo data structures and algorithms

The CPU-first library uses the exact Mojo release pinned in [pixi.toml](../pixi.toml).
See the [Kiln project map](kiln.md) for current coverage, proposed module
boundaries and priorities against Boost HEAD. The [combined checks](combined-checks.md)
cover both development branches through E232 and F204.
See [E233–E393 verification](e-series/verification-233-393.md) for
the subsequent numerical work, reproduction steps and comparison limits.

## Remaining work

Start with the [Boost and Kiln inventory](../README.md#boost-and-kiln-at-a-glance)
for supported subsets and gaps by module. Kiln implements E001–E393 and
F001–F431. Continue [grayscale morphology](../prompts/e-persistent.md#wave-99--grayscale-morphology)
with E394, rectangular closing. Resume the F series with F432 in
[wave 108](f-series/review-wave108.md). The F-series reviews below record
the checks for each group in the [persistent queue](../prompts/persistent.md#blue0--24-waves).
Each review describes the tested domain and hardware.

The [E-series](../prompts/e-series.md) covers the first 144 numerical
assignments. The [next 48](../prompts/e-next.md) and the [40 extensions](../prompts/e-extensions.md)
are complete. The [E233–E264 queue](../prompts/e-numerics.md) is complete.
The [continued numerical queue](../prompts/e-persistent.md) covers
E265–E424. Its first 32 waves, E265–E392, are complete.

| Work | Implemented | Open |
|---|---|---|
| [Original assignments](../prompts/README.md#original-independent-queues) | All 15, including integer sorting and streaming statistics | Further optimization depends on workload measurements |
| [Structures expansion](blue1/audit.md) | B01–B32 | The [separate A list](../prompts/expansion/blue0.md) is a design reference. Check for overlap with C and E before selecting an item. |
| [Algorithms and numerics](horizon.md#components) | C01–C128 | [Verification limits](horizon.md#verification-scope-and-integration) |
| [Structures and graphs](blue1/horizon.md) | D01–D128 | [Per-CPU checks and known discrepancies](blue1/horizon_status.md) |
| [Integers, fixed geometry and sampling](../prompts/e-series.md) | E001–E032, through [piecewise linear sampling](e-series/piecewise-linear.md) and [uniform sphere points](e-series/sphere.md) | [Wave 8 verification and limits](e-series/review-wave08.md) |
| [Numerical methods](../prompts/e-series.md#wave-9--polynomials) | E033–E060, [polynomials](e-series/review-wave09.md), [root solvers](e-series/review-wave10.md), [series](e-series/review-wave11.md), [derivatives](e-series/review-wave12.md), [Hermite interpolation](e-series/review-wave13.md), [paths and sampled data](e-series/review-wave14.md) and [integration](e-series/review-wave15.md), plus earlier [interpolation](interpolation.md), [quadrature](quadrature.md) and [central differences](numerical-stability.md) | [Domain and convergence limits](integration.md) |
| [Statistics and functions](../prompts/e-series.md#wave-16--inference) | [Sample statistics](sample-statistics.md), [resampling](resampling.md), E061–E064 [inference](e-series/review-wave16.md), E065–E068 [model checks](e-series/review-wave17.md), E069–E072 [the gamma family](e-series/review-wave18.md) with E073–E076 [probability kernels](e-series/review-wave19.md), E077–E080 [real special functions](e-series/review-wave20.md), E081–E084 [orthogonal bases](e-series/review-wave21.md), E085–E088 [spectral tools](e-series/review-wave22.md), E089–E092 [wave functions](e-series/review-wave23.md), E093–E096 [symmetric elliptic integrals](e-series/review-wave24.md) and E097–E100 [Legendre integrals and Jacobi functions](e-series/review-wave25.md) | [Real-domain limits](elliptic-integrals.md) |
| [Probability](../prompts/e-series.md#wave-26--positive-continuous-laws) | [Normal, binomial, Poisson and empirical CDFs](distributions.md), E101–E104 [positive laws](e-series/review-wave26.md), E105–E108 [bounded laws](e-series/review-wave27.md), E109–E112 [location and scale](e-series/review-wave28.md), E113–E116 [classical inference](e-series/review-wave29.md), E117–E120 [count laws](e-series/review-wave30.md), E121–E124 [radii and maxima](e-series/review-wave31.md), E125–E128 [noncentral laws](e-series/review-wave32.md) and E129–E132 [specialized laws](e-series/review-wave33.md) | [Support and inversion limits](specialized-distributions.md) |
| [Random sampling](../prompts/e-series.md#wave-34--count-generation) | E133–E136 [binomial, negative binomial, geometric and Poisson draws](e-series/review-wave34.md), E137–E140 [gamma, beta, chi-squared and F draws](e-series/review-wave35.md) and E141–E144 [Student, Weibull, inverse Gaussian and extreme-value draws](e-series/review-wave36.md) | [Stream and support limits](count-sampling.md) |
| [Exact arithmetic](../prompts/e-next.md) | E145–E148 [signed big integers, arithmetic and interchange](e-series/review-wave37.md), E149–E152 [quotients, bits and square roots](e-series/review-wave38.md) and E153–E156 [exact fractions and binary64 rounding](e-series/review-wave39.md) | [Costs and representation](big-integer.md) |
| [Wide words](../prompts/e-next.md#wave-40--wide-machine-integers) | E157–E160 [saturation, rounded division, midpoint and byte fields](e-series/review-wave40.md) | [Residual representation](integer-128.md) |
| [Static ratios](../prompts/e-next.md#wave-41--static-ratios) | E161–E164 [reduction, arithmetic, order and common ticks](e-series/review-wave41.md) | [Compile-time limits](static-ratio.md) |
| [Decimals](../prompts/e-next.md#wave-42--decimal-quantities) | E165–E168 [finite values, sums, text and rounding](e-series/review-wave42.md) | [Precision and scale](decimal64.md) |
| [Decimal arithmetic](../prompts/e-next.md#wave-43--decimal-arithmetic) | E169–E172 [products, quotients, fused sums and stepping](e-series/review-wave43.md) | [Adjacent values](decimal64.md#products-quotients-and-stepping) |
| [Structured matrices](../prompts/e-next.md#wave-44--structured-matrices) | E173–E176 [symmetric and Hermitian storage, products and updates](e-series/review-wave44.md) | [Packed order](packed-matrix.md) |
| [Tensor products](../prompts/e-next.md#wave-45--tensor-contractions) | E177–E180 [outer products, axis transforms and contractions](e-series/review-wave45.md) | [Axes and reduction order](tensor-products.md) |
| [Explicit ODE methods](../prompts/e-next.md#wave-46--explicit-ode-methods) | E181–E184 [RK4, midpoint, Cash–Karp and fixed grids](e-series/review-wave46.md) | [Clock and stage checks](explicit-steps.md) |
| [Adaptive integration](../prompts/e-next.md#wave-47--adaptive-integration) | E185–E188 [controlled endpoints, dense observations, budgets and callbacks](e-series/review-wave47.md) | [Stopping and resuming](adaptive-integration.md) |
| [Separable and stiff ODEs](../prompts/e-next.md#wave-48--stiff-and-separable-systems) | E189–E192 [symplectic and implicit methods](e-series/review-wave48.md) | [Jacobian, convergence and time derivative](stiff-steps.md) |
| [Joint markers](../prompts/e-extensions.md#wave-49--joint-and-weighted-marker-estimates) | E193–E196 [quantiles and cumulative distributions](e-series/review-wave49.md) | [Weight units and rank guarantees](quantile-markers.md) |
| [Histograms and tails](../prompts/e-extensions.md#wave-50--histograms-and-tails) | E197–E200 [density, quantiles and tail means](e-series/review-wave50.md) | [Calibration and retained ranks](streaming-tails.md) |
| [Weighted moments](../prompts/e-extensions.md#wave-51--weighted-moments) | E201–E204 [covariance, raw moments, skewness and excess](e-series/review-wave51.md) | [Weight and merge conventions](weighted-moments.md) |
| [Signal measurements](../prompts/e-extensions.md#wave-52--signal-statistics) | E205–E208 [sparsity, streaming SNR and moment estimates](e-series/review-wave52.md) | [Projection and model assumptions](signal-metrics.md) |
| [Stable transforms](../prompts/e-extensions.md#wave-53--stable-transforms) | E209–E212 [sigmoid, log odds and log-space sums](e-series/review-wave53.md) | [Infinite and subnormal inputs](log-transforms.md) |
| [Elementary differences](../prompts/e-extensions.md#wave-54--elementary-differences) | E213–E216 [powers, roots and cardinal sine](e-series/review-wave54.md) | [Small increments and limits](elementary-differences.md) |
| [Word streams](../prompts/e-extensions.md#wave-55--reproducible-word-streams) | E217–E220 [SplitMix64 and xoshiro256](e-series/review-wave55.md) | [Seeds, lanes and continuation](random-words.md) |
| [Objective minimization](../prompts/e-extensions.md#wave-56--objective-minimization) | E221–E224 [scalar, gradient and box methods](e-series/review-wave56.md) | [Budgets and supplied objectives](objective-minimization.md) |
| [Structured systems](../prompts/e-extensions.md#wave-57--dense-structure) | E225–E228 [banded rows and triangular solves](e-series/review-wave57.md) | [Storage and pivots](banded-triangular.md) |
| [Complex sparse products](../prompts/e-extensions.md#wave-58--complex-sparse-products) | E229–E232 [assembly, adjoints and multiplication](e-series/review-wave58.md) | [Ordering and temporary storage](complex-sparse.md) |
| [Compressed vectors](../prompts/e-numerics.md#wave-59--sparse-vectors) | E233–E236 [assembly, scaled addition, dot and outer products](e-series/review-wave59.md) | [Rounding and storage limits](sparse-vector.md) |
| [Floating-point steps](../prompts/e-numerics.md#wave-60--floating-point-steps) | E237–E240 [movement, distance, spacing and diagnostics](e-series/review-wave60.md) | [Zero, overflow and saturation](float-steps.md) |
| [Conditioning and convergence](../prompts/e-numerics.md#wave-61--conditioning-and-convergence) | E241–E244 [sum and evaluation conditioning, AGM and centered fractions](e-series/review-wave61.md) | [Exact rounding and budgets](conditioning.md) |
| [Exact counting](../prompts/e-numerics.md#wave-62--exact-counting) | E245–E248 [factorials, signed products, binomial coefficients and Fibonacci numbers](e-series/review-wave62.md) | [Bit budgets and word costs](exact-counting.md) |
| [Uniform splines and vector curves](../prompts/e-numerics.md#wave-63--uniform-splines-and-vector-curves) | E249–E252 [cardinal basis, quadratic and quintic interpolation and vector barycentric curves](e-series/review-wave63.md) | [Knot and derivative conventions](uniform-splines.md) |
| [Sampling from existing laws](../prompts/e-numerics.md#wave-64--sampling-from-existing-laws) | E253–E256 [Laplace, Cauchy, lognormal and hyperexponential draws](e-series/review-wave64.md) | [Open units, order and tails](law-sampling.md) |
| [Alternative expansions and quadrature](../prompts/e-numerics.md#wave-65--alternative-expansions-and-quadrature) | E257–E260 [Engel and Lüroth digits, nested cubature and box integration](e-series/review-wave65.md) | [Exact prefixes and budgets](alternative-quadrature.md) |
| [Elliptic complements](../prompts/e-numerics.md#wave-66--elliptic-complements) | E261–E264 [Carlson RG, Legendre D, Jacobi zeta and Heuman’s lambda](e-series/review-wave66.md) | [Real arcs and endpoints](elliptic-complements.md) |
| [Weighted tails](../prompts/e-persistent.md#wave-67--weighted-tails) | E265–E268 [Weighted cuts, whole and coherent means with variates](e-series/review-wave67.md) | [Exact mass and ties](weighted-tails.md) |
| [Checked numeric conversions](../prompts/e-persistent.md#wave-68--checked-numeric-conversions) | E269–E272 [Checked floating destinations and SIMD diagnostics](e-series/review-wave68.md) | [Range and precision](float-conversion.md) |
| [Signed array views](../prompts/e-persistent.md#wave-69--signed-array-views) | E273–E276 [Reindexing, negative steps and rank reduction](e-series/review-wave69.md) | [Labels and borrowed projections](indexed-tensor.md) |
| [Exact fixed matrices](../prompts/e-persistent.md#wave-70--exact-fixed-matrices) | E277–E280 [Exact minors, cofactor tables, adjugates and rational inverses](e-series/review-wave70.md) | [Integer matrix bounds](exact-matrix.md) |
| [Histogram matching and adaptive equalization](../prompts/e-persistent.md#wave-71--histogram-matching-and-adaptive-equalization) | E281–E284 [Gray and color matching, integer clipping and tiled blending](e-series/review-wave71.md) | [Exact byte maps](intensity.md) |
| [Mixed partial derivatives](../prompts/e-persistent.md#wave-72--mixed-partial-derivatives) | E285–E288 [Second-order jets, checked composition and Hessian batches](e-series/review-wave72.md) | [Mixed derivative rules](mixed-jet.md) |
| [Interval elementary functions](../prompts/e-persistent.md#wave-73--interval-elementary-functions) | E289–E292 [Fixed-point enclosures for exp, log, sine and cosine](e-series/review-wave73.md) | [Integer reduction and bounds](interval-elementary.md) |
| [Mixed histograms](../prompts/e-persistent.md#wave-74--mixed-histograms) | E293–E296 [Typed axes, checked flow storage, slicing and ordered projection](e-series/review-wave74.md) | [Mixed bin contracts](mixed-histogram.md) |
| [Integer text](../prompts/e-persistent.md#wave-75--integer-text) | E297–E300 [Signed and unsigned 128-bit formatting, parsing and bounded writes](e-series/review-wave75.md) | [Wide text contracts](integer-text.md) |
| [Decimal special values](../prompts/e-persistent.md#wave-76--decimal-special-values) | E301–E304 [Signed zero, classification, total order and propagation](e-series/review-wave76.md) | [Extended decimal64](decimal-special.md) |
| [Custom dimensions](../prompts/e-persistent.md#wave-77--custom-dimensions) | E305–E308 [Typed bases, dimension algebra, exact scales and mixed readings](e-series/review-wave77.md) | [Dimension contracts](custom-dimensions.md) |
| [Sparse matrix transforms](../prompts/e-persistent.md#wave-78--sparse-matrix-transforms) | E309–E312 [Signed diagonals, scaling and transposed products](e-series/review-wave78.md) | [Ordering and storage](sparse-transforms.md) |
| [Adaptive Rosenbrock integration](../prompts/e-persistent.md#wave-79--adaptive-rosenbrock-integration) | E313–E316 [Trial solves, feedback and cubic snapshots](e-series/review-wave79.md) | [Ownership and error control](rosenbrock-control.md) |
| [Orthogonal polygon overlays](../prompts/e-persistent.md#wave-80--orthogonal-polygon-overlays) | E317–E320 [Parity rings, counted rectangles and region algebra](e-series/review-wave80.md) | [Exact set operations](orthogonal-overlay.md) |
| [Spherical paths](../prompts/e-persistent.md#wave-81--spherical-paths) | E321–E324 [Distance, headings and great-circle projections](e-series/review-wave81.md) | [Spherical route geometry](spherical-paths.md) |
| [Threshold tails](../prompts/e-persistent.md#wave-82--threshold-tails) | E325–E328 [Strict exceedances, exact excess moments and return levels](e-series/review-wave82.md) | [Generalized Pareto tails](threshold-tails.md) |
| [Fourier transforms](../prompts/e-persistent.md#wave-83--fourier-transforms) | E329–E332 [Reusable complex and real plans, scaled convolution](e-series/review-wave83.md) | [Fourier plans](fourier-transforms.md) |
| [Growing histograms](../prompts/e-persistent.md#wave-84--growing-histograms) | E333–E336 [Extensible axes, signed shifts and atomic batch growth](e-series/review-wave84.md) | [Growing bins](growing-histograms.md) |
| [Noncentral samplers](../prompts/e-persistent.md#wave-85--noncentral-samplers) | E337–E340 [Shifted normal ratios and Poisson mixtures](e-series/review-wave85.md) | [Noncentral draws](noncentral-samplers.md) |
| [Hexadecimal floating point](../prompts/e-persistent.md#wave-86--hexadecimal-floating-point) | E341–E344 [Exact binary32 and binary64 strings, bounded writes and ties-even parsing](e-series/review-wave86.md) | [Hexadecimal floats](hex-float.md) |
| [Image derivatives](../prompts/e-persistent.md#wave-87--image-derivatives) | E345–E348 [Signed Sobel planes, second differences and exact box sums for Hessian and Harris responses](e-series/review-wave87.md) | [Image derivatives](image-derivatives.md) |
| [Hyperbolic intervals and arctangent](../prompts/e-persistent.md#wave-88--hyperbolic-intervals-and-arctangent) | E349–E352 [Outward sinh, cosh, tanh and atan using fixed-point reduction](e-series/review-wave88.md) | [Hyperbolic intervals and arctangent](interval-hyperbolic.md) |
| [Affine image sampling](../prompts/e-persistent.md#wave-89--affine-image-sampling) | E353–E356 [Inverse affine maps, nearest and bilinear sampling and clipped output](e-series/review-wave89.md) | [Affine image sampling](image-sampling.md) |
| [Wide products](../prompts/e-persistent.md#wave-90--wide-products) | E357–E360 [Checked multiply-add and rounded product division on 128-bit words](e-series/review-wave90.md) | [Wide products](wide-products.md) |
| [Exact binomial inference](../prompts/e-persistent.md#wave-91--exact-binomial-inference) | E361–E364 [One-sided bounds, central coverage and directional or equal-tail tests](e-series/review-wave91.md) | [Exact binomial inference](binomial-inference.md) |
| [Sparse triangular solves](../prompts/e-persistent.md#wave-92--sparse-triangular-solves) | E365–E368 [Borrowed CSR validation, substitution, transpose and batched solves](e-series/review-wave92.md) | [Sparse triangular solves](csr-solve.md) |
| [Circular transforms](../prompts/e-persistent.md#wave-93--circular-transforms) | E369–E372 [Periodic products, lag sums and one-sided energy](e-series/review-wave93.md) | [Circular transforms](circular-transforms.md) |
| [Mixed histogram transforms](../prompts/e-persistent.md#wave-94--mixed-histogram-transforms) | E373–E376 [Exact and partial groups, consuming permutation and checked merge](e-series/review-wave94.md) | [Mixed transforms](mixed-transforms.md) |
| [Exact affine units](../prompts/e-persistent.md#wave-95--exact-affine-units) | E377–E380 [Canonical coordinates, absolute conversion, difference and translation](e-series/review-wave95.md) | [Affine units](affine-units.md) |
| [Spherical projections](../prompts/e-persistent.md#wave-96--spherical-projections) | E381–E384 [Principal Mercator and arbitrary-center stereographic maps and inverses](e-series/review-wave96.md) | [Spherical projections](spherical-projections.md) |
| [Haar transforms](../prompts/e-persistent.md#wave-97--haar-transforms) | E385–E388 [Packed analysis, synthesis, multilevel decomposition and thresholding](e-series/review-wave97.md) | [Haar transforms](haar.md) |
| [Positive stream means](../prompts/e-persistent.md#wave-98--positive-stream-means) | E389–E392 [Geometric and harmonic means with optional nonnegative weights](e-series/review-wave98.md) | [Positive means](positive-means.md) |
| [Grayscale morphology](../prompts/e-persistent.md#wave-99--grayscale-morphology) | E393 [Clipped rectangular opening](gray-morphology.md#e393--opening) | [Opening checks](gray-morphology.md#verification) · E394–E396 remain open |

Other useful work includes [container gaps](#boost-family-coverage-after-integration),
[SIMD probing](#track-b-cpu-simd-opportunities) and the proposed
[package split](kiln.md#split-order). Keep current imports working.

## Blue0 after Horizon

The [first 40 targets](../prompts/f-series.md) are available in the
package. The [next 40](../prompts/f-continuation.md) are implemented through F080.
The [following 40](../prompts/f-next.md) are implemented through F120.
The [next 48](../prompts/f-extensions.md) are implemented through F168.
The [adapter queue](../prompts/f-adapters.md) continues through F208.
The [next adapters](../prompts/nuccore.md#wave-53) and subsequent
waves follow the [frozen build procedure](f-series/verification.md).
The [verification record](f-series/checks-f205-f431.md) covers F205–F431
and the [continuation queue](../prompts/f-persistent.md) reaches F460.

| IDs | Scope | Validation |
|---|---|---|
| F001–F004 | [SIMD hash probes](hash-probing.md), [grouped values](hash-multimap.md), [bulk MT19937](mt19937-bulk.md), [streaming and record CRC](crc.md) | [Wave 1](f-series/review-wave01.md) |
| F005–F008 | [Hex codec](hex-codec.md), [integer prefixes and output](integer-text.md), [ASCII trim](ascii-trim.md) | [Wave 2](f-series/review-wave02.md) |
| F009–F012 | [Split ranges and escaped lists](byte-splitting.md), [Boyer–Moore and byte replacement](byte-search.md) | [Wave 3](f-series/review-wave03.md) |
| F013–F016 | [Permutation plans, stable partition, two-way merge and adjacent runs](sequence-rearrangement.md) | [Wave 4](f-series/review-wave04.md) |
| F017–F020 | [Byte and floating-point radix order](radix-ordering.md), [single-pass selection](single-pass-selection.md), [ForwardList](forward-list.md) | [Wave 5](f-series/review-wave05.md) |
| F021–F024 | [Paired and weighted moments, rolling variance and P² quantiles](streaming-summaries.md) | [Wave 6](f-series/review-wave06.md) |
| F025–F028 | [Rational and checked arithmetic](checked-values.md), [three-valued logic and blocked Bloom filters](packed-masks.md) | [Wave 7](f-series/review-wave07.md) |
| F029–F032 | [Multidimensional arrays and slices](multi-array.md), [sparse matrix products](sparse-products.md) | [Wave 8](f-series/review-wave08.md) |
| F033–F036 | [Vertex properties, bandwidth, pseudo-peripheral seeds and wavefront](graph-layout.md) | [Wave 9](f-series/review-wave09.md) |
| F037–F040 | [Strided views, filters, transforms, zipped inputs and iterator scans](lazy-ranges.md) | [Wave 10](f-series/review-wave10.md) |
| F041–F044 | [Checked conversions, rounding and clipping](numeric-conversion.md), [packed SIMD fields](endian.md#consecutive-integer-fields) and [transactional batches](records.md) | [Wave 11](f-series/review-wave11.md) |
| F045–F048 | [Quantifiers, last matches, partition queries and sorted prefixes](sequence-queries.md) | [Wave 12](f-series/review-wave12.md) |
| F049–F052 | [Literal, character and offset tokens, trimming and compressing runs](tokenization.md) | [Wave 13](f-series/review-wave13.md) |
| F053–F056 | [Transform scans, reversal, labels and adjacent selection](range-composition.md) | [Wave 14](f-series/review-wave14.md) |
| F057–F060 | [Multidimensional histograms, weighted batches, projection and rebinning](multidimensional-histograms.md) | [Wave 15](f-series/review-wave15.md) |
| F061–F064 | [Degrees, Sloan ordering, edge coloring and extremal mean cycles](graph-metrics.md) | [Wave 16](f-series/review-wave16.md) |
| F065–F068 | [Simplification, densification, Fréchet and Hausdorff distances](polyline-geometry.md) | [Wave 17](f-series/review-wave17.md) |
| F069–F072 | [Property trees, paths, INI and JSON](property-tree.md) | [Wave 18](f-series/review-wave18.md) |
| F073–F076 | [URI normalization, query and path edits, relative resolution](url-editing.md) | [Wave 19](f-series/review-wave19.md) |
| F077–F080 | [Range transfer, variable reservations, addressable priorities and Dijkstra queues](addressable-storage.md) | [Wave 20](f-series/review-wave20.md) |
| F081–F084 | [Interleaved color views, grayscale, planes and alpha](color.md) | [Wave 21](f-series/review-wave21.md) |
| F085–F088 | [Closed real intervals, arithmetic, split division and polynomial bounds](real-intervals.md) | [Wave 22](f-series/review-wave22.md) |
| F089–F092 | [Whole-field integers, Booleans, reals, policies and columns](field-conversion.md) | [Wave 23](f-series/review-wave23.md) |
| F093–F096 | [Declarations, command lines, settings and typed values](program-options.md) | [Wave 24](f-series/review-wave24.md) |
| F097–F100 | [Byte windows, newline filters, counters and tees](byte-streams.md) | [Wave 25](f-series/review-wave25.md) |
| F101–F104 | [Byte regular expressions, full matches, disjoint ranges and literal replacement](byte-regex.md) | [Wave 26](f-series/review-wave26.md) |
| F105–F108 | [Exact tick rounding, civil time of day, epoch offsets and ISO timestamps](civil-time.md) | [Wave 27](f-series/review-wave27.md) |
| F109–F112 | [SI quantities, derived units, scale conversions and absolute temperatures](si-units.md) | [Wave 28](f-series/review-wave28.md) |
| F113–F116 | [Contiguous byte runs, movable objects and retained or tracked interning](block-pools.md) | [Wave 29](f-series/review-wave29.md) |
| F117–F120 | [Ordered signals, scoped connections, blocking and reentrant results](event-signal.md) | [Wave 30](f-series/review-wave30.md) |
| F121–F124 | [Lexical path components, edits, normalization and routes](posix-path.md) | [Wave 31](f-series/review-wave31.md) |
| F125–F128 | [Byte parsers, sequences, ordered choices and repetitions](byte-parser.md) | [Wave 32](f-series/review-wave32.md) |
| F129–F132 | [Grammar search, splitting and replacement](byte-parser.md#searching-and-editing) | [Wave 33](f-series/review-wave33.md) |
| F133–F136 | [Positional patterns, integer fields, quotes and writer joins](positional-format.md) | [Wave 34](f-series/review-wave34.md) |
| F137–F140 | [Intrusive lists, splice, independent hooks and a queue](intrusive.md) | [Wave 35](f-series/review-wave35.md) |
| F141–F144 | [Pointer sequence, transfer, clone and map](pointer-container.md) | [Wave 36](f-series/review-wave36.md) |
| F145–F148 | [Alignment, byte views, typed buffers and arenas](alignment.md) | [Wave 37](f-series/review-wave37.md) |
| F149–F152 | [Scope exit, success, failure and resource ownership](scope.md) | [Wave 38](f-series/review-wave38.md) |
| F153–F156 | [Hierarchical state machines and deferred events](state-machine.md) | [Wave 39](f-series/review-wave39.md) |
| F157–F160 | [Typed archives and versioned records](archive.md) | [Wave 40](f-series/review-wave40.md) |
| F161–F164 | [SPSC queues, latest values and bounded reservations](handoff.md) | [Wave 41](f-series/review-wave41.md) |
| F165–F168 | [Weighted modularity, contraction and Louvain clustering](community.md) | [Wave 42](f-series/review-wave42.md) |
| F169–F172 | [Generation, substitution and indexed views](substitution.md) | [Wave 43](f-series/review-wave43.md) |
| F173–F176 | [Joined spans, strided windows, keys and values](borrowed.md) | [Wave 44](f-series/review-wave44.md) |
| F177–F180 | [Composition, flow, flipping and binding](function-adapters.md) | [Wave 45](f-series/review-wave45.md) |
| F181–F184 | [Counted construction, extension and fixed results](sequence-builder.md) | [Wave 46](f-series/review-wave46.md) |
| F185–F188 | [Typed segments, borrowing, visitation and selection](variant-collection.md) | [Wave 47](f-series/review-wave47.md) |
| F189–F192 | [Bounded UTF-8, UTF-16 and UTF-32 conversion](stream-text.md#f189f192--unicode-recovery) | [Wave 48](f-series/review-wave48.md) |
| F193–F196 | [Quoted paths, directional erasure and joins](text-fields.md) | [Wave 49](f-series/review-wave49.md) |
| F197–F200 | [Numeric IPv4 and IPv6 values and bounded writers](ip-address.md) | [Wave 50](f-series/review-wave50.md) |
| F201–F204 | [Wall time, decimal seconds and progress](elapsed-time.md) | [Wave 51](f-series/review-wave51.md) |
| F205–F208 | [Graph augmentation](graph-augmentation.md), [clustering](betweenness-clustering.md) and [sampling](random-spanning-tree.md) | [Wave 52](f-series/review-wave52.md) |
| F209–F212 | [Stable bounded copies, fallible sinks and indirect reads](bounded-selection.md) | [Wave 53](f-series/review-wave53.md) |
| F213–F216 | [AVL hooks, stable insertion, equal ranges and unlinking](intrusive-avl.md) | [Wave 54](f-series/review-wave54.md) |
| F217–F220 | [Independent hash hooks, unique keys, buckets and rehashing](intrusive-hash.md) | [Wave 55](f-series/review-wave55.md) |
| F221–F224 | [Edge, keyed, transformed and composed property maps](property-maps.md) | [Wave 56](f-series/review-wave56.md) |
| F225–F228 | [Padded and three-way zip, shared traversal and indexed projection](zip-adapters.md) | [Wave 57](f-series/review-wave57.md) |
| F229–F232 | [Numbered groups, captured spans and replacement references](regex-captures.md) | [Wave 58](f-series/review-wave58.md) |
| F233–F236 | [Immutable JSON replacement, insertion and removal](json-edits.md) | [Wave 59](f-series/review-wave59.md) |
| F237–F240 | [Scheme, authority, path and query setters](uri-editor.md) | [Wave 60](f-series/review-wave60.md) |
| F241–F244 | [Resumable line filters](line-filters.md) | [Wave 61](f-series/review-wave61.md) |
| F245–F248 | [Bounded owners, eviction, rotation and cloning](pointer-ring.md) | [Wave 62](f-series/review-wave62.md) |
| F249–F252 | [Borrowed insertion, conflict policies, merge and pages](hash-batches.md) | [Wave 63](f-series/review-wave63.md) |
| F253–F256 | [Endpoint policies, membership and set operations](continuous-intervals.md) | [Wave 64](f-series/review-wave64.md) |
| F257–F260 | [Transferable handles and ownership checks](pairing-handles.md) | [Wave 65](f-series/review-wave65.md) |
| F261–F264 | [Tuple prefixes, transactional modification and rollback](index-edits.md) | [Wave 66](f-series/review-wave66.md) |
| F265–F268 | [DOT nodes, edges, labels and properties](graphviz.md) | [Wave 67](f-series/review-wave67.md) |
| F269–F272 | [GraphML keys, nodes, edges and documents](graphml.md) | [Wave 68](f-series/review-wave68.md) |
| F273–F276 | [Bounded INFO reading, escaping and writing](property-info.md) | [Wave 69](f-series/review-wave69.md) |
| F277–F280 | [Typed captures, tuples, optionals and repetitions](parse-attributes.md) | [Wave 70](f-series/review-wave70.md) |
| F281–F284 | [Saved paths, selective reset and event-aware entry](state-history.md) | [Wave 71](f-series/review-wave71.md) |
| F285–F288 | [Priority changes, one-shot listeners, bounded recursion and deferred removal](signal-delivery.md) | [Wave 72](f-series/review-wave72.md) |
| F289–F292 | [Typed windows, checked layouts, aligned scratch and reuse](aligned-scratch.md) | [Wave 73](f-series/review-wave73.md) |
| F293–F296 | [Borrowed unpacking, move-only permutations, prefix binding and fused calls](tuple-calls.md) | [Wave 74](f-series/review-wave74.md) |
| F297–F300 | [Sampled splitters, scalar and SIMD histograms, stable distribution and parallel sorting](sample-sort.md) | [Wave 75](f-series/review-wave75.md) |
| F301–F304 | [Encoded user, password, literal host and port edits](uri-fields.md) | [Wave 76](f-series/review-wave76.md) |
| F305–F308 | [Pointer add, subtree copy, move and atomic batches](json-operations.md) | [Wave 77](f-series/review-wave77.md) |
| F309–F312 | [Sliding windows, chunks, adjacent pairs and flattening](span-groups.md) | [Wave 78](f-series/review-wave78.md) |
| F313–F316 | [Entity decoding, pull tokens and mixed-content XML](property-xml.md) | [Wave 79](f-series/review-wave79.md) |
| F317–F320 | [Typed keys, node indexing, edge resolution and GraphML reading](read-graphml.md) | [Wave 80](f-series/review-wave80.md) |
| F321–F324 | [Intrusive treap hooks, priority insertion, ranges and unlink](intrusive-treap.md) | [Wave 81](f-series/review-wave81.md) |
| F325–F328 | [Hash-indexed owners, checked insertion, extraction and transfer](pointer-hash.md) | [Wave 82](f-series/review-wave82.md) |
| F329–F332 | [Positionals, implicit values, styles and typed notifications](program-options.md) | [Wave 83](f-series/review-wave83.md) |
| F333–F336 | [DOT tokens, scoped defaults, chains and document input](read-graphviz.md) | [Wave 84](f-series/review-wave84.md) |
| F337–F340 | [Exact decimal equality, test guards and patch wire format](json-patch.md) | [Wave 85](f-series/review-wave85.md) |
| F341–F344 | [Drive and network roots, components, joining and normalization](windows-path.md) | [Wave 86](f-series/review-wave86.md) |
| F345–F348 | [Padded triples, dynamic columns and bounded projections](zip-adapters.md) | [Wave 87](f-series/review-wave87.md) |
| F349–F352 | [Continuous insertion, removal, intersection and membership](continuous-sets.md) | [Wave 88](f-series/review-wave88.md) |
| F353–F356 | [Heterogeneous subsequences, borrowed joins, paired visits and folds](tuple-sequences.md) | [Wave 89](f-series/review-wave89.md) |
| F357–F360 | [Rearming, initial state, conditions and checked resource replacement](scope.md) | [Wave 90](f-series/review-wave90.md) |
| F361–F364 | [Policy-based cuts, counts, stable grouping and sorting](sample-sort.md) | [Wave 91](f-series/review-wave91.md) |
| F365–F368 | [Push, pop, append numeric blocks and test for common bits](dynamic-bitset.md) | [Wave 92](f-series/review-wave92.md) |
| F369–F372 | [Relabeling, ordered selections, reachable rows and transported properties](graph-copy.md) | [Wave 93](f-series/review-wave93.md) |
| F373–F376 | [Explicit environment pairs, command splitting and option descriptions](program-options.md) | [Wave 94](f-series/review-wave94.md) |
| F377–F380 | [Read-only residents, duplicate recovery, extraction and transfer between projections](pointer-hash.md) | [Wave 95](f-series/review-wave95.md) |
| F381–F384 | [Reordering, bulk removal and detached subtree copies](property-tree.md) | [Wave 96](f-series/review-wave96.md) |
| F385–F388 | [Noncapturing groups, boundaries, case folding and counts](byte-regex.md) | [Wave 97](f-series/review-wave97.md) |
| F389–F392 | [Value and text merging, ordered plans and generated patches](json-merge.md) | [Wave 98](f-series/review-wave98.md) |
| F393–F396 | [Reversal, rotation, ordered transfer and stable link sorting](intrusive.md) | [Wave 99](f-series/review-wave99.md) |
| F397–F400 | [Borrowed products, checked indexing and bounded SIMD projection](cartesian.md) | [Wave 100](f-series/review-wave100.md) |
| F401–F404 | [Pair extraction, checked replacement, partner exchange and merge](bimap.md) | [Wave 101](f-series/review-wave101.md) |
| F405–F408 | [Live LRU removal, eviction, capacity and weight changes](cache-edits.md) | [Wave 102](f-series/review-wave102.md) |
| F409–F412 | [Ordered events, cancellation, depth limits and predecessor witnesses](bfs-events.md) | [Wave 103](f-series/review-wave103.md) |
| F413–F416 | [Chunk boundaries, strict diagnostics, alphabets and optional padding](base64.md) | [Wave 104](f-series/review-wave104.md) |
| F417–F420 | [Canonical networks, exact text and bounded batch membership](ip-network.md) | [Wave 105](f-series/review-wave105.md) |
| F421–F424 | [Field order, wire tags, item budgets and rollback](archive.md) | [Wave 106](f-series/review-wave106.md) |
| F425–F428 | [Port-qualified endpoints, strict updates and flattened output](read-graphviz.md) | [Wave 107](f-series/review-wave107.md) |
| F429–F431 | [Borrowed filename, parent, stem and extension](windows-path.md) | [Wave 108 (partial)](f-series/review-wave108.md) |

The E-series owns numerical methods and probability.
For a single persistent session use the [two-worktree guide](../prompts/paired.md).

## CPU algorithms on Mojo 1.3.0

| Need | Public API and contract |
|---|---|
| Turn counts into offsets | [inclusive_scan and exclusive_scan](scan.md) |
| Group records by a 32-bit key | [integer_sort](integer-sort.md) |
| Combine means and variances | [RunningStats](statistics.md), [paired, weighted and rolling summaries](streaming-summaries.md) |
| Estimate a percentile online | [P² quantiles](streaming-summaries.md#p²-quantiles) |
| Locate runs in sorted data | [lower_bound, upper_bound and equal_range](bounds.md) |
| Partition by rank or retain a prefix | [nth_element and smallest_k](selection.md) |
| Reconcile ordered streams with duplicates | [Sorted set operations](sorted-sets.md) |
| Fit a line, check dependence or normality, measure signal power | [Model checks](model-checks.md) |
| Compare means or test a sequence | [Student, known-variance, runs and Ljung–Box tests](inference.md) |
| Reuse a binary delimiter | [HorspoolPattern](horspool.md) |
| Parse records or convert a packed array | [Checked endian fields](endian.md) |

See [measurements](algorithm-benchmarks.md) for the tested workloads and
[comparison procedures](references.md#shared-sources-for-the-cpu-algorithms)
for the Boost module revisions. The package name remains `datastructures`.

## Structure comparisons

BinarySearchTree and
RedBlackTree pass Boost.Intrusive
semantic comparisons; BTree passes a Boost.Container set semantic comparison.
DynamicBitSet passes a Boost.DynamicBitset semantic comparison.
OrderStatisticTree passes a Boost.MultiIndex ranked-index semantic comparison.
BallTree uses an explicit outward-rounded distance contract and passes a
Boost.Geometry R-tree semantic adapter comparison. Boost C++ is the sole external
comparison target. No comparative performance results are claimed. See
[references](references.md).

Also implemented: `PriorityQueue` (comparator adapter over stdlib BinaryHeap),
`BoundedQueue` (fixed-capacity rejecting FIFO over stdlib Deque),
`LazySegmentTree` with affine sum updates, and `SparseTable` for static
idempotent aggregates. See [queue adapters](queue-adapters.md) and
[range queries](range-queries.md). The original queue inspection covers Mojo 1.1.0.
[CircularBuffer](circular-buffer.md) returns evicted values, accepts a zero
limit and exposes two borrowed spans alongside Mojo 1.3.0's bounded Deque.

## What actually needs filling

Use CLRS, [*Introduction to Algorithms*](https://mitpress.mit.edu/9780262046305/introduction-to-algorithms/),
as the starting curriculum and algorithmic foundation. Boost remains the sole
external implementation comparison target. A topic's usefulness and algorithmic
contract determine its place in the library; an identified Boost counterpart
enables an external comparison.

Prioritize a practical subset: disjoint sets; balanced search trees and useful
augmentations; graph traversal, connectivity, spanning trees, shortest paths,
and flow. Record stdlib overlap for sorting, selection, hashing, and heaps; duplication is allowed.
Dynamic programming and greedy techniques should inform concrete algorithms
and examples. This is a proposed implementation order, not a chapter-by-chapter port.

For each selected topic, record the CLRS edition/section, preconditions,
invariants, complexity argument, stdlib overlap, and Boost counterpart if known.
A missing counterpart defers the external comparison, not necessarily native
implementation or independent correctness tests. SIMD remains a separate
optimization track after the scalar contract is established.

The standard library provides `List`, `Dict`, `Set`, `Array`, `Span`, `Optional`,
`Counter`, `Deque`, `BinaryHeap`, `LinkedList`, an inline `BitSet`, and a
self-balancing interval tree for interval search. These may serve as building
blocks and baselines. Duplication is allowed without proving a capability gap
or speedup. Record overlap against the pinned release.
([Mojo collections index](https://mojolang.org/docs/std/collections/))

Disjoint sets, Fenwick trees, segment trees, generic ordered maps, and tries
are candidate gaps based on the collections index. Before implementing a
candidate, inspect the pinned release's APIs and source. The `algorithm`
exports emphasize functional and vectorized operations.
([Mojo algorithm index](https://mojolang.org/docs/std/algorithm/))

Boost C++ is the sole external implementation design and comparison target for now, including SIMD work. Independent native models remain appropriate correctness oracles. Defer comparisons without an identified Boost counterpart. Pin revisions before benchmarking.

## KMP matching (implemented)

`KMPPattern[T]` and `KMPStringPattern` own reusable compiled patterns, with
first/all overlapping matches and explicit empty-pattern boundary semantics.
Preprocessing plus search is O(m+n+1); persistent storage O(m+1). String offsets
are UTF-8 bytes. See the [contract and tests](kmp.md) and
[pinned Boost.Algorithm comparison](references.md#kmp-matching).

## Track A: common structures and algorithms

All bounds below assume constant-time primitive arithmetic, element moves, comparisons, and supplied operations unless stated otherwise. Account separately for expensive keys or user-defined operations. `n` is element count, `V` vertices, `E` edges, `U` the bit universe, and `w` machine-word bits.

### Phase 1: a small, useful foundation

| Component | Typical use | Required contract and complexity | C++ comparison source |
|---|---|---|---|
| Unbalanced binary search tree (first selected target) | Ordered unique keys, CLRS Chapter 12 foundation | O(h) search/removal, O(h) insertion plus amortized O(1) append; h can reach n. Occasional buffer growth costs O(n). [Implemented contract](binary-search-tree.md) | [Boost.Intrusive bstree](https://github.com/boostorg/intrusive/blob/cefbd8c0c0540dffd9c03299b96c88c7a6ab80b5/include/boost/intrusive/bstree.hpp) |
| Disjoint-set union | Connectivity, Kruskal, component sizes | Union by size plus path compression; initialization/storage O(n); union/find O(α(n)) amortized, not worst-case O(1) | [Boost disjoint sets](https://github.com/boostorg/graph/blob/develop/include/boost/pending/disjoint_sets.hpp) |
| Fenwick tree | Point updates, prefix/range sums, frequencies | O(log(n+1)) worst-case update/query; O(n) build/copy/reset/storage. Signed wrapping arithmetic, half-open ranges. [Implemented contract](fenwick-tree.md) | Deferred: suitable Boost counterpart not yet identified |
| Iterative segment tree | Range min/max/sum and custom aggregates | Associative operation plus identity; O(n) build/storage, O(log n) worst-case point update/range query, O(1) whole-range aggregate. Preserve order for noncommutative operations. [Implemented contract](iterative-segment-tree.md) | Deferred: suitable Boost counterpart not yet identified |
| Dynamic bitset | Dense membership, subset DP, bulk set operations | [Implemented scalar/SIMD contract](dynamic-bitset.md): runtime-sized backing words; membership/update O(1), bulk Boolean operations/count O(ceil(U/w)); resize O(ceil(max(old,new)/w)) | [Boost dynamic_bitset.hpp](https://github.com/boostorg/dynamic_bitset/blob/develop/include/boost/dynamic_bitset/dynamic_bitset.hpp) |

The ordinary BST and the subsequently selected red-black tree are implemented with Boost semantic comparisons. BTree is also implemented as a scalar owning ordered set with compile-time minimum degree; see [its contract](b-tree.md) for variable-degree bounds and the Boost.Container semantic comparison. FenwickTree is implemented with native exhaustive and model-based tests; its external comparison remains deferred because no suitable Boost counterpart is identified. SegmentTree is implemented with configurable monoid policies and native tests for ordered range aggregates; its external comparison has the same gap.

### Rollback connectivity (implemented)

`RollbackDisjointSet` complements the path-compressing DSU with union by size,
read-only O(log(n+1)) queries/merges, snapshot depths and O(1) undo per logged
merge. Preallocated history preserves worst-case bounds; component sizes and
counts restore exactly. See [the contract and token lifetime rules](rollback-disjoint-set.md).
Native partition-model tests are implemented; a suitable Boost rollback
counterpart is not identified, so external comparison is deferred.

### Compressed integer sets (implemented scalar baseline)

`RoaringBitmap` complements dense DynamicBitSet with a full UInt32 domain and
allocated containers only for occupied high-16-bit prefixes. Sorted arrays and
bitmaps convert at 4096/4097 members. Membership, insertion/removal, ascending
snapshots, union and intersection are implemented; see the
[contract, pair-specific bounds and tests](roaring-bitmap.md). Run containers,
serialization and SIMD remain future work. No suitable Boost compressed-set
counterpart has been identified, so external comparison is deferred. Native
Boolean-model tests establish semantics; no performance advantage is claimed.

### Scalar hash containers (implemented)

`HashMap[K,V,hash_key]` and `HashSet[K,hash_key]` establish the CLRS fourth-edition
Chapter 11 scalar baseline. Linear probing bounds live load to
1/2 and occupied load to 3/4, with tombstones and same-capacity cleanup. Expected
O(1) lookup/removal and amortized insertion depend on hash distribution; worst
probe cost is O(n+d+1), and adversarial rehash can be quadratic. See the
[contract and proofs](scalar-hash-containers.md) and pinned
[Boost.Unordered flat-container semantic comparison](references.md#scalar-hash-containers).
The optional [grouped control array](hash-probing.md) preserves scalar probe
order. It also supports [multimap groups](hash-multimap.md). Mojo 1.3.0
Dict and Set provide SwissTable-based associative collections.

[MultiIndex](multi-index.md) adds two consistent views over one payload.
A unique hash key gives expected O(1) lookup. Ordered duplicates share a
red-black tree with O(log(n+1) + k + 1) range reporting.

[BiMap](bimap.md) owns each pair once, with separate equivalence and
hash policies per side. Two chained indexes provide expected O(1)
lookup and expected amortized O(1) updates in O(n+1) space.

### Phase 2: range updates and ordered collections

| Component | Contract and complexity target | Reference |
|---|---|---|
| Lazy segment tree (implemented) | O(n) build/storage and O(log n) worst-case range update/query under constant-time mapping/composition; [action laws and contracts](range-queries.md) | Deferred: suitable Boost counterpart not yet identified |
| Ordered flat map/set (implemented) | `FlatMap` and `FlatSet`: O(log(n+1)) search, O(n+1) worst-case insertion/erasure through shifts; O(C+1) retained-capacity storage. Owning snapshots and comparator-unique keys. [Contract and tests](flat-containers.md) | [Pinned Boost.Container flat_map/flat_set comparison](references.md#boostcontainer-flat-ordered-containers) |
| Balanced ordered map/set | Ordered set implemented as RedBlackTree: logarithmic height and O(log(n+1)) operations under constant-time key/allocation assumptions; O(n) storage. [Contract](red-black-tree.md). [OrderStatisticTree](order-statistic-tree.md) adds zero-based select and lower-bound rank in O(log(n+1)), following CLRS fourth edition §§17.1–17.2; Boost.MultiIndex ranked indices are its comparison target. OrderedMap and OrderedMultiSet are implemented with shared red-black balancing; [contracts and bounds](ordered-map-multiset.md) | [Boost map.hpp](https://github.com/boostorg/container/blob/develop/include/boost/container/map.hpp), [tree implementation](https://github.com/boostorg/container/blob/develop/include/boost/container/detail/tree.hpp) |

The static [sparse table](range-queries.md) is implemented: O(1) queries require
idempotent operations and O(n log(n+1)) preprocessing/storage. Secondary backlog:
further indexed collection variants. Resolve their
API need and specific reference before implementation. Trie costs depend on
alphabet and child representation. The [indexed priority queue](indexed-priority-queue.md) is
implemented for rescheduling and future shortest-path updates: fixed dense IDs,
generic priorities, deterministic ties, O(U) index and O(n) live heap storage.
Heap work is logarithmic; geometric buffer growth/shrink adds separately
documented amortized allocation work. Boost.Heap mutable binary d_ary_heap
supplies the semantic comparison. The new comparator PriorityQueue uses stdlib
BinaryHeap directly for payloads without mutable IDs.

### Byte trie (implemented scalar baseline)

`ByteTrie[T]` stores arbitrary byte keys with owning values, exact lookup,
erase, sorted prefix enumeration and longest-prefix lengths. Sorted sparse
sibling chains have at most 256 children: lookup/erase are O(L+1), insertion
is amortized O(L+1) with arena growth accounted separately. See the
[contract, invariants and tests](byte-trie.md). A separate
[RadixMap](blue1/radix_map.md) compresses paths.
No suitable Boost trie counterpart is identified; external comparison is
deferred, with an independent native linear model checking semantics.

### Self-adjusting ordered set (implemented)

`SplayTree[T]` provides explicit mutating membership, insert/remove, extrema and
sorted snapshots. Bottom-up splaying gives O(log(n+1)) amortized access/update,
with O(n+1) worst cases and no height guarantee. Dense owning storage retains
historical capacity; appending adds amortized O(1) allocation work. See the
[contract, potential argument and validation](splay-tree.md). Boost.Intrusive
`splaytree` is the pinned semantic target. No speed advantage is claimed.

### Scapegoat ordered set (implemented)

`ScapegoatTree[T]` adds read-only O(log(n+1)) worst-case lookup with partial
rebuilding instead of rotations or per-node balance metadata. Fixed
alpha=1/sqrt(2) gives exact integer thresholds; insertion/removal are
O(log(n+1)) amortized and O(n+1) worst case. Rebuilding uses O(n) temporary
indices; retained capacity may reflect historical size. See the
[contract, proofs and validation](scapegoat-tree.md) and pinned Boost.Intrusive
`sgtree` semantic comparison. No comparative performance claim is made.

### Interval algebra (implemented)

`IntervalSet[T]` joins overlapping/touching half-open coverage and implements
union, intersection, difference and symmetric difference. `IntervalMap[T,P]`
splits on updates, combines overlapping values and joins equal neighbors,
absorbing identity-valued segments. It also supports assignment, erasure,
clipping and pointwise whole-map combination. Red-black storage gives
O(log(s+1)) point lookup, O(log(s+1) + k) mutation of a range meeting k segments
and O(s+t+1) binary combination. See [contracts, invariants and tests](interval-algebra.md).
Boost.ICL joining interval_set/interval_map supplies the pinned semantic
comparison. The stdlib interval tree preserves a different contract.
[Continuous intervals](continuous-intervals.md) support all four
endpoint policies, numeric lane predicates and inline difference results.

### Heap variants (value API implemented)

`DAryHeap`, `BinomialHeap`, `FibonacciHeap`, `PairingHeap`, and `SkewHeap`
provide owning push/peek/pop/copy/clear/merge with compile-time ordering.
[Contracts, invariants and bounds](heaps.md) distinguish algorithm work from
arena transfer: node-heap merge moves/remaps donor storage and does not have
constant-time public meld. The separate [addressable Fibonacci heap](addressable-storage.md#addressable-priorities)
adds priority updates, cascading cuts and erasure by key. Iterators and
stable references remain open. D-ary has
compile-time arity and linear-time bottom-up construction. Stdlib BinaryHeap
already supplies a binary max-heap. All variants have native model tests and
pinned Boost.Heap semantic comparisons; no speed advantage is claimed.

### Interval overlap (implemented)

[IntervalOverlapTree](interval-overlap-tree.md) owns closed intervals and preserves
duplicates with never-reused, tree-local integer IDs. Red-black max-high
augmentation follows CLRS fourth edition §17.3. Insert, delete by ID and one-witness
search are O(log(n+1)) worst-case under constant-cost endpoint/allocation
assumptions. An auxiliary balanced ID index is included in O(n) total storage;
all-overlaps uses O(n) traversal. Mojo's existing interval tree is half-open and
has a different API. Boost.Geometry R-tree boxes paired with IDs provide a pinned
semantic comparison; Boost.ICL merging semantics are not substituted.

### Static spatial queries (implemented)

`BallTree[D, leaf_capacity]` owns a finite Float64 snapshot with original input
IDs and exact queries under its documented upper-distance convention. Balanced
count partitions guarantee termination, including identical points. Storage is
O(nD); construction is O(nD log(n+1) + n log²(n+1)). Nearest may visit every point;
kNN selection is O(nt) and radius-result ordering O(m²), where t=min(k,n) and m
is output count. See the [full contract and validation](ball-tree.md).

No direct Boost ball-tree counterpart was established. Boost.Geometry R-tree is
used only for matching spatial-query semantics through tie/radius adapters, not
as a ball-tree design or performance equivalent. Stdlib List/Array provide owning
storage; the inspected Mojo 1.1.0 collection exports do not list a ball tree.

### Dynamic spatial indexing (implemented)

`RTree[T,D,capacity]` adds owning dynamic closed boxes with duplicate-preserving
IDs, generic payloads, quadratic splitting, same-level reinsertion on deletion,
intersection and [nearest-box queries](r-tree.md#nearest-closed-boxes).
See [contract, bounds, and validation](r-tree.md).
It passes a pinned Boost.Geometry comparison. The bulk builders support
[one-axis](blue1/packed_r_tree.md) and [two-axis packing](blue1/tiled_r_tree.md).
Alternative dynamic split policies remain open.

### Search-tree variants

**AVL, splay, scapegoat, and treap are implemented**, with owning keys, native
invariant tests and pinned Boost.Intrusive semantic comparisons. See their
[AVL](avl-tree.md), [splay](splay-tree.md), and [scapegoat](scapegoat-tree.md)
contracts. The [treap contract](treap.md) specifies deterministic seeds, priority
ties, iterative ownership and conditional expected bounds.
Use the owning ordered-set API
established by BinarySearchTree/RedBlackTree as the baseline; intrusive Boost
ownership is a comparison difference, not a native API requirement.

| Variant | Required contract | Boost.Intrusive target |
|---|---|---|
| AVL (implemented) | Height balance; worst-case O(log(n+1)) search/update; [contract](avl-tree.md) | `avl_set.hpp`, `avltree_algorithms.hpp` |
| Splay (implemented) | Access restructuring; amortized O(log(n+1)), single operation O(n); document mutating lookup | `splay_set.hpp`, `splaytree_algorithms.hpp` |
| Scapegoat (implemented) | Rebuilding balance; worst-case logarithmic lookup, amortized logarithmic updates with O(n) individual rebuild; explicit balance parameter | `sg_set.hpp`, `sgtree_algorithms.hpp` |
| Treap (implemented) | Search-key and priority heap order; O(h+1) tree work, conditional expected logarithmic bounds, worst-case O(n+1); amortized buffer growth tracked separately. [Contract](treap.md) | `treap_set.hpp`, `treap_algorithms.hpp` |

Treap was checked against the pinned Boost.Intrusive treap with matching key,
priority and duplicate semantics; see [the comparison](references.md#treap).
The complete Boost 1.85.0 archive contains all four target public headers.
No comparative performance result is claimed for any variant.

### Static forest queries (implemented)

`RootedForest` validates parent forests with iterative traversal;
`BinaryLiftingLCA` provides O(n log(n+1)+1) preprocessing/storage and
O(log(n+1)) queries. `HeavyLightDecomposition` maps vertex paths and subtrees
to ranges; `HeavyLightTree[M]` answers ordered, noncommutative path aggregates,
subtree queries and point assignment in O(log(n+1)). [`LevelAncestor`](level-ancestor.md)
finds kth ancestors in O(1) after an O(n+1) build. See [contracts and validation](tree-queries.md). Boost comparison
is deferred pending a suitable public counterpart; no speed claim is made.


### Phase 3: algorithms built on the foundation

`AdjacencyListGraph` and immutable `CSRGraph` are implemented for fixed dense
integer vertex IDs, loops, and parallel edges. They provide nonallocating
read-only neighbor views, amortized O(1) insertion, and O(V+E) storage and
order-preserving conversion. See [graph storage](graph-storage.md) for API,
allocation bounds, CLRS fourth edition §20.1 invariants, and the passing pinned
Boost.Graph comparison. [Graphviz](graphviz.md) and [GraphML](graphml.md)
output preserve isolated
vertices, parallel edges and the order within each row. BFS, iterative DFS and topological ordering are now
implemented through a shared `DirectedGraph` interface; see their
[contracts and validation](graph-algorithms.md). Dijkstra and Kruskal now accept
weighted edge lists with checked Int64 arithmetic; see their
[contracts and validation](weighted-graph-algorithms.md). Bounds assume the documented constant-time graph accessors.

| Algorithms | Target contract | C++ comparison source |
|---|---|---|
| BFS, iterative DFS, topological order (implemented) | O(V+E+1) worst-case time and O(V+1) output/auxiliary storage; owned distances/parents and DFS forests, explicit unreachable and cycle behavior. [Contract](graph-algorithms.md) | [Pinned Boost.Graph comparison](references.md#boostgraph-traversal-algorithms) |
| Dijkstra, Kruskal (implemented) | Checked Int64 weights; Dijkstra O(E+V log(V+1)+1) with a Fibonacci heap, or O((V+E) log(V+1)) for nonempty graphs with an indexed binary heap. Kruskal minimum spanning forest O(V+E log(E+1)+1), including initialization and ordering; O(V+E+1) total storage. [Contract](weighted-graph-algorithms.md) | [Pinned Boost.Graph comparison](references.md#boostgraph-weighted-algorithms) |
| [A*](astar.md) (implemented) | Single goal, consistent heuristic, Fibonacci or indexed queue, O(E+V log(V+1)) by default plus heuristic work, O(V) beyond adjacency | [Boost.Graph](references.md#boostgraph-point-to-point-a) |
| Bellman–Ford (implemented) | Signed Int64 shortest paths, source-reachable negative-cycle flag, exact intermediate arithmetic; O(V+VE+1) worst-case time, O(V+1) auxiliary/output space. [Contract](weighted-graph-algorithms.md#bellmanford) | [Pinned Boost.Graph comparison](references.md#boostgraph-bellmanford) |
| Floyd–Warshall (implemented) | Checked signed Int64 all-pairs distances, separate reachability, path reconstruction and global negative-cycle flag; O(V³+E+1) time, O(V²+1) work/output storage. [Contract](floyd-warshall.md) | [Pinned Boost.Graph comparison](references.md#boostgraph-floydwarshall) |
| Maximum flow / minimum cut (implemented) | Checked Int64 capacities, explicit paired residual arcs, per-edge flows and cut certificate; highest-label push–relabel O(V+VE+V² √E) worst-case time, textbook `edmonds_karp` O(VE²), O(V+E+1) storage. [Contract](maximum-flow.md) | [Pinned Boost.Graph comparison](references.md#boostgraph-maximum-flow) |
| Bipartite matching (implemented) | Hopcroft–Karp matching pairs, mutual mate arrays and minimum vertex cover; O((V+E) sqrt(V)+1) time, O(V+E+1) storage. [Contract](bipartite-matching.md) | [Pinned Boost.Graph cardinality comparison](references.md#boostgraph-bipartite-matching) |
| Minimum-cost flow (implemented) | Nonnegative Int64 costs/capacities; capacity-scaled shortest paths with potentials and optional flow limit, checked output arithmetic. O((V+E)² log(F+1) log(V+1)+V² √E) worst-case time for flow value F, O(V+E+1) space. [Contract](minimum-cost-flow.md) | [Pinned Boost.Graph comparison](references.md#boostgraph-minimum-cost-flow) |
| Strongly connected components, 2-SAT (implemented) | Iterative SCC with a deduplicated condensation DAG in O(V+E+1); signed-literal 2-SAT assignments or explicit UNSAT in O(N+C+1). [Contract](scc-two-sat.md) | [Pinned Boost.Graph SCC comparison](references.md#boostgraph-scc-and-2-sat); direct Boost 2-SAT counterpart not identified |
| Z algorithm, suffix array and LCP (implemented) | [Z array](search-replace.md#c81--z-array) and [adjacent LCP](blue1/adjacent_lcp.md) take O(n+1) time. [Byte suffix array](blue1/suffix_array.md) construction also takes O(n+1) time. | [Boost.Range mismatch oracle for Z](references.md#c81--z-array), native suffix models |

Later, demand-driven additions: modular arithmetic and convolution. Avoid starting with the entire Boost surface. The goal is a coherent library for frequent problems, with demonstrated contracts for each addition.

### Neural-network evolution machinery (implemented)

[NEAT](neat.md) adds scalar owning network genomes, persistent historical
markings, structural/weight mutations, homologous crossover, compatibility
and deterministic species grouping, with synchronous recurrent execution.
Selection remains separate; examples compose variation with NSGA-II and
[MAP-Elites](map-elites.md) behavioral archive selection.
Species fitness sharing, reproduction quotas and stagnation control remain
future work. No suitable Boost counterpart is identified; external comparison
is deferred. Native correctness tests establish the scalar baseline.

### Stochastic optimization

| Order | Algorithm | Status and intended use | Boost target |
|---|---|---|---|
| High | CMA-ES | Implemented scalar positive-weight full-covariance solver with cumulative step-size adaptation, explicit seeds and evaluation budgets. [Contract](cma-es.md) | Not established; external comparison deferred |
| 1 | Differential evolution | Scalar DE/rand/1/bin implemented for bounded continuous parameter fitting, with explicit seeds, strict evaluation budgets and owned results. [Contract](differential-evolution.md) | [Pinned Boost.Math](references.md#boostmath-differential-evolution); multi-seed quality checks, no trajectory or performance parity claim |
| 2 | Binary genetic algorithm | Scalar bitset minimizer implemented with tournament selection, one-point crossover, bit mutation, one elite, explicit seeds and evaluation budgets. [Contract](binary-genetic-algorithm.md) | Not established; external comparison deferred |
| 3 | Simulated annealing | Implemented: generic owning candidates, seeded neighborhoods, geometric cooling, strict budgets and best-so-far results. [Contract](simulated-annealing.md) | Not established; external comparison deferred |
| 4 | NSGA-II | Implemented scalar generic population solver, Pareto ranking and crowding selection with independent native validation. [Contract](nsga-ii.md) | Not established; external comparison deferred |
| 5 | NSGA-III | After NSGA-II: scalar fixed-reference solver and standalone selection implemented, with current-set normalization. [Contract and remaining extensions](nsga-iii.md) | Not established; external comparison deferred |
| 6 | Estimation-of-distribution algorithms | Scalar compact GA implemented: seeded independent-bit model, pairwise updates, optional margins and exact call budgets. [Contract](compact-genetic-algorithm.md). UMDA remains future work. | Not established; external comparison deferred |
| 7 | MAP-Elites | Implemented scalar generic grid archive and seeded search with NEAT integration, uniform occupied-cell sampling, and strict per-cell elitism. [Contract](map-elites.md) | Not established; external comparison deferred |
| 8 | MOEA/D | Implemented scalar Tchebycheff decomposition with fixed weight neighborhoods and immediate replacement. Setup O(P²*(M+T)), per child O(T*M), storage O(P*(M+T)), plus genome/callback costs and expected constant-time random draws. [Contract and extensions](moea-d.md) | Not established; external comparison deferred |

The initial solver specializes objective types and reuses stdlib owning buffers
and explicit Philox state. Simulated annealing supplies associated candidate
types and neighborhoods; NSGA-II adds genome types and variation policies.
Fixed dimensions remain demand-driven. Solution quality is tested across fixed seeds without
claiming a global optimum. CLRS fourth edition Chapter 5 informs randomized
analysis; the DE design target is Boost.Math, not a CLRS algorithm.

### Gradient-based optimization (implemented)

`lbfgs` adds scalar unconstrained Float64 minimization with user-supplied value
and gradient, limited-memory inverse-Hessian updates, strong-Wolfe bracketed
line search and explicit failure statuses. See [contract and bounds](lbfgs.md).
Per iteration: O((m+L)n) arithmetic plus callbacks; O(mn+n) storage. Mojo 1.1.0
List supplies owned storage; inspected algorithm exports have no L-BFGS.
CLRS fourth edition §§2.1, 3.1 provide invariant/asymptotic foundations;
Nocedal–Wright second edition supplies numerical background. No suitable Boost
counterpart identified: external comparison deferred. L-BFGS-B remains future
work. This complements the existing derivative-free minimizers.

### Expression-tree genetic programming (implemented)

Scalar arithmetic expression trees and a seeded elitist GP minimizer now support
symbolic regression, with tournament selection, subtree crossover/mutation,
protected arithmetic, strict evaluation budgets and node/depth limits.
See [contracts, scope and validation](genetic-programming.md). General programs,
Boolean rule grammars, automatic subroutines and SIMD remain future extensions.
No suitable Boost counterpart is identified; external comparison is deferred.

### Monte Carlo tree search (implemented)

Scalar `monte_carlo_tree_search` adds generic deterministic state/action policies,
UCT selection, seeded uniform rollouts, fixed-perspective max/min turns and
bounded node storage/depth. See [contract and bounds](monte-carlo-tree-search.md).
CLRS fourth edition §10.3 and Chapter 5 supply tree/randomization foundations;
Kocsis–Szepesvári 2006 supplies UCT. Stdlib List/Optional/Philox provide building
blocks, with no MCTS API identified in inspected collection/algorithm exports.
No suitable Boost counterpart is identified; external comparison is deferred.
Stochastic transitions, transpositions, tree reuse and SIMD remain future work.


### Bayesian optimization (implemented)

Scalar `bayesian_optimization` composes a small dense fixed-parameter Gaussian
process, expected improvement, and existing DE acquisition search for expensive
deterministic continuous objectives. It has separate objective/acquisition
budgets and normalized box coordinates. `GaussianProcess` and
`expected_improvement` are reusable independently. See the
[contract, numerical limits and bounds](bayesian-optimization.md).
CLRS fourth edition Chapter 28 supplies linear-system foundations; Frazier's
pinned tutorial supplies GP/BO background. Stdlib List/math/Philox supply building
blocks. No suitable Boost counterpart is identified; external comparison is
deferred. Hyperparameter fitting, noisy EI, incremental factorizations and SIMD
remain future work; no performance advantage is claimed.

## Boost family coverage after integration

This historical checklist counts 26 container families originally missing
against Boost 1.85.0, including stdlib coverage and grouping map/set variants.
One representative covers a family here. The [module inventory](../README.md#boost-and-kiln-at-a-glance)
uses a different unit and counts only Kiln's own APIs.

| Category | Originally absent | Still absent | Coverage and gaps |
|---|---:|---:|---|
| Sequence and flat containers | 6 | 0 | Includes [StableVector](blue1/stable_vector.md), [DeVector](blue1/devector.md) and [ForwardList](forward-list.md) |
| Associative capabilities | 4 | 0 | [FlatMultiMap](blue1/flat_multimap.md), [RankedMultiMap](blue1/ranked_multimap.md) and [HashMultiSet](blue1/hash_multiset.md) cover both remaining groups. [HashMultiMap](hash-multimap.md) retains distinct payloads. |
| Heap variants | 5 | 0 | All five have value-queue APIs |
| Search-tree variants | 4 | 0 | AVL, splay, scapegoat and treap are implemented |
| Interval algebra | 2 | 0 | Joining and [split sets](blue1/split_interval_set.md) and [maps](blue1/split_interval_map.md) with half-open bounds |
| Spatial indexing | 1 | 0 | Dynamic quadratic R-tree and bulk packing |
| Concurrent containers | 4 | 3 | [Single-producer queue](handoff.md) implemented. Stack, multi-producer queue and concurrent hash map/set remain open. |
| **Total** | **26** | **3** | **23 families represented** |

[Addressable Fibonacci priorities](addressable-storage.md#addressable-priorities)
support cascading cuts. The [mutable d-ary heap](blue1/handle_heap.md)
supports handle updates. Node-heap public merge includes donor arena transfer.
R-tree dynamic splits use a quadratic policy. Flat interval storage has
linear single-range updates.

## Track B: CPU SIMD opportunities

SIMD usually accelerates a contiguous kernel or metadata layout; it does not automatically improve a data structure's asymptotic bound. Start with operations that have independent work across lanes. The sequence below is a project recommendation based on the referenced designs, not a benchmark result.

| Order | Candidate | Vectorization opportunity and limits | Comparison target |
|---|---|---|---|
| 1 | Dynamic-bitset Boolean operations, cardinality and fused intersection count (implemented) | Scalar default and explicit SIMD widths; scalar small-input path and word tails. Still O(ceil(U/w)) work at fixed width. [Contract and measured limits](dynamic-bitset-simd.md) | [Boost dynamic bitset](https://github.com/boostorg/dynamic_bitset/blob/develop/include/boost/dynamic_bitset/dynamic_bitset.hpp) |
| 2 | Flat hash map/set | [Grouped probing](hash-probing.md) implemented. Check the [measurements](f-series/review-wave01.md) before choosing a width. Scalar remains the default | [Boost.Unordered](https://www.boost.org/doc/libs/latest/libs/unordered/doc/html/unordered/intro.html), [source](https://github.com/boostorg/unordered) |

Stdlib Dict/Set overlap does not block a new hash table. Inspect their implementations as useful context and document differences. Compare memory use, distributions, and operation mixes against Boost. Additional SIMD structures await a suitable Boost reference.

Retain a native scalar path for every SIMD kernel. Test empty inputs, sizes below a vector width, exact widths, tails, unaligned starts, aliasing rules, and adversarial distributions. Begin with compile-time target selection; runtime ISA dispatch is a separate feature to justify and validate. Do not require AVX-512 or equate larger vector width with faster code.

## Use metaprogramming to express contracts

Mojo supports compile-time parameters, `comptime` evaluation and control flow,
and trait specialization. Use these for element types, monoid policies, bitset
word types, and measured vector-width choices. Check syntax against the pinned
compiler when consulting the [metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
and [Modular metaprogramming article](https://www.modular.com/blog/metaprogramming).

A segment-tree policy should expose an identity and ordered combination; a lazy-tree policy additionally exposes mapping and composition. Traits can check available operations, but cannot prove associativity or the action laws: documentation and law-oriented tests remain necessary. Specialize only dimensions that eliminate real work; avoid a combinatorial family of public types before workloads justify it. Benchmark code size and compilation cost when specialization becomes substantial.

Infer dimensions and origins from operands where the type already carries them.
Name a shared dimension when operands or a result must agree on it. Use
read-only spans for borrowed contiguous inputs and keep existing list overloads
where callers rely on literal conversion. For an interior reference, express
the storage origin in the signature and check that Mojo rejects use after a
mutation that invalidates the reference. Keep an owned result when callers
need a snapshot that survives mutation.

## Evidence and reference workflow

Production implementations and maintained tests/benchmarks are native Mojo. External Boost C++ harnesses may exchange deterministic traces and outputs with Mojo programs without becoming runtime dependencies.

1. Keep upstream checkouts, their builds and licenses under gitignored `sources/`; pin commit IDs in tracked benchmark/reference documentation. Keep scratch code in gitignored `experiments/` and raw profiles/results in gitignored `profiling/`.
2. For each feature, record its contract, upstream source/commit, deterministic seeds, and oracle protocol. Compare semantic results, not implementation details: DSU representatives and hash iteration order need not match.
3. Test small exhaustive cases and randomized operation sequences against a simple model, then an upstream implementation. Include empty/singleton containers, duplicates, invalid boundaries, numeric limits and allocation/growth boundaries.
4. Justify bounds from loops and invariants. Where useful, instrument operation counts across increasing sizes; timings alone do not prove O() correctness. Label worst-case, expected and amortized claims separately.
5. Benchmark optimized Mojo and optimized references with the same data, semantic contract, target ISA and timed region. Separate construction/allocation from steady-state operations; record compiler versions, flags, CPU, sizes, seeds, warmup/repetition policy and variability. Consume results so dead-code elimination cannot remove work.
6. Promote an optimization only after scalar parity and repeatable measurements. Publish concise tracked findings and reproduction commands; raw artifacts remain in `profiling/`. No speedup target is established by this research.

Boost uses the [Boost Software License 1.0](https://www.boost.org/LICENSE_1_0.txt). Preserve applicable notices when adapting code. The Mojo project license has not yet been selected.

Stable documentation can describe another release. Check APIs and candidate gaps
against the exact compiler pin in `pixi.toml`.

### SmallVector with inline capacity (implemented)

[`StaticVector[T,N]`](static-vector.md) owns the fixed inline prefix with
checked O(1) end operations and O(1+n−i) indexed shifts. It also supplies
SmallVector's inline storage and lifecycle operations.

`SmallVector[T,N]` owns contiguous inline storage with heap spill: O(1) checked
indexing and amortized O(1) append, with O(n) growth. Move-only elements,
conditional copying, retained capacity, and explicit invalidation are covered
by [the contract and native tests](small-vector.md). Pinned Boost.Container
`small_vector` is the external semantic counterpart. No speed claim is made.
