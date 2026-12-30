# Examples by topic

The [examples directory](../examples) contains runnable clients.
[API contracts](.) give ownership rules, bounds and comparison limits.

For a quick change, run the [matching test and example](combined-checks.md#fast-iteration).
Run all examples with `pixi run example`. For one series, use
`pixi run example-e-series` or `pixi run example-f-series`.
[CPU comparisons](cross-cpu.md) and [Apple arm64 measurements](e-series/review-wave04.md)
describe the specific revisions and workloads tested.

## Choosing a SIMD width

```mojo
from std.sys import simd_width_of
from datastructures import DynamicBitSet

def main() raises:
    var flags = DynamicBitSet(130, True)
    comptime width = simd_width_of[UInt64]()
    print(flags.count[1](), flags.count[width]())  # 130 130
```

`pixi run example-dynamic-bitset` shows the same choice for an intersection.
A width is a lane count. The compiler specializes each call for its target.
[Timing by width](dynamic-bitset-simd.md) depends on operation and input size.
Check each numerical contract for floating-point options such as
`--fp-mode contract=off`.

## Example commands

| Task | Run after `pixi run` |
|---|---|
| [Use an aligned arena](alignment.md) | `example-aligned-arena` |
| [Roll back on failure](scope.md) | `example-scope-fail` |
| [Multiply a packed symmetric matrix](packed-matrix.md) | `example-symmetric-matvec` |
| [Handle deferred events](state-machine.md) | `example-state-deferral` |
| [Contract a pair of tensors](tensor-products.md) | `example-tensor-contraction` |
| [Detect weighted communities](community.md) | `example-louvain` |
| [Step a stiff system](stiff-steps.md) | `example-rosenbrock4` |
| [Estimate weighted quantiles together](quantile-markers.md) | `example-weighted-quantiles` |
| [Read and write typed records](archive.md) | `example-archive-record` |
| [Transfer a batch between endpoints](handoff.md) | `example-spsc-batch` |
| [Integrate at observation times](adaptive-integration.md) | `example-integrate-times` |
| [Generate a lazy sequence](substitution.md) | `example-generated` |
| [Read two buffers as one](borrowed.md) | `example-joined-view` |
| [Chain two typed functions](function-adapters.md) | `example-flow` |
| [Query a lower or upper tail](streaming-tails.md) | `example-tail-quantile` |
| [Merge weighted moments](weighted-moments.md) | `example-weighted-kurtosis` |
| [Fill a bounded sequence](sequence-builder.md) | `example-generate-values` |
| [Visit heterogeneous records by type](variant-collection.md) | `example-visit-segments` |
| [Combine clean and noisy streams](signal-metrics.md) | `example-centered-snr` |
| [Add log probabilities](log-transforms.md) | `example-logsumexp` |
| [Evaluate a perturbed power](elementary-differences.md) | `example-pow1p` |
| [Decode malformed UTF-8](stream-text.md#f189f192--unicode-recovery) | `example-utf8-to-utf32` |
| [Keep two orderings over the same records](intrusive.md) | `example-intrusive-hooks` |
| [Transfer a range of owners](pointer-container.md) | `example-pointer-transfer` |
| [Round a decimal product and sum once](decimal64.md) | `example-decimal-fma` |
| [Normalize a path](posix-path.md) | `example-path-normalize` |
| [Choose a grammar alternative](byte-parser.md) | `example-parse-choice` |
| [Rewrite matched ranges](byte-parser.md#searching-and-editing) | `example-parse-transform` |
| [Take an integer square root](big-integer.md) | `example-big-sqrt` |
| [Inspect a binary64 value exactly](big-rational.md) | `example-fraction-float` |
| [Choose a common clock period](static-ratio.md) | `example-ratio-gcd` |
| [Round a 128-bit quotient](integer-128.md) | `example-rounded-division` |
| [Reuse a format pattern](positional-format.md) | `example-positional-format` |
| [Join values into a writer](positional-format.md#writing-a-sequence) | `example-write-join` |
| [Quote a path](text-fields.md) | `example-quote-path` |
| [Read an IPv6 literal](ip-address.md) | `example-ipv6-address` |
| [Report incremental progress](elapsed-time.md) | `example-progress-display` |
| [Read and combine settings](program-options.md) | `example-option-values` |
| [Parse typed columns](field-conversion.md) | `example-convert-column` |
| [Normalize line endings](byte-streams.md) | `example-newline-filter` |
| [Navigate a document](property-tree.md) | `example-property-path` |
| [Resolve a relative reference](url-editing.md) | `example-resolve-uri` |
| [Update a heap priority](addressable-storage.md) | `example-addressable-fibonacci-heap` |
| [Find an extremal mean cycle](graph-metrics.md) | `example-mean-cycle` |
| [Simplify a line](polyline-geometry.md) | `example-simplify-polyline` |
| [Convert image pixels](color.md) | `example-rgb-gray` |
| [Project histogram axes](multidimensional-histograms.md) | `example-histogram-project` |
| [Bound a polynomial](real-intervals.md) | `example-interval-horner` |
| [Evaluate elliptic functions](elliptic-integrals.md) | `example-jacobi-elliptic` |
| [Compute a count quantile](count-distributions.md) | `example-hypergeometric-distribution` |
| [Compute a noncentral tail](noncentral-distributions.md) | `example-noncentral-t-distribution` |
| [Generate simulation words](random-words.md) | `example-splitmix64` |
| [Minimize an objective on an interval](objective-minimization.md) | `example-brent-minimum` |
| [Solve a triangular system](banded-triangular.md) | `example-triangular-solve` |
| [Multiply complex sparse matrices](complex-sparse.md) | `example-complex-product` |
| [Accumulate a sum condition number](conditioning.md) | `example-summation-condition` |
| [Estimate the conditioning of a function](conditioning.md) | `example-evaluation-condition` |
| [Compute an arithmetic–geometric mean](conditioning.md) | `example-agm` |
| [Expand a centered fraction](conditioning.md) | `example-centered-fraction` |
| [Build exact factorials and double factorials](exact-counting.md) | `example-big-factorial` |
| [Multiply rising or falling integer factors](exact-counting.md) | `example-shifted-factorial` |
| [Compute an exact binomial coefficient](exact-counting.md) | `example-binomial-coefficient` |
| [Return consecutive Fibonacci numbers](exact-counting.md) | `example-fibonacci` |
| [Evaluate a centered B-spline and its derivatives](uniform-splines.md) | `example-cardinal-b-spline` |
| [Interpolate uniform samples with a quadratic spline](uniform-splines.md) | `example-uniform-quadratic-spline` |
| [Evaluate a quintic spline and both derivatives](uniform-splines.md) | `example-uniform-quintic-spline` |
| [Share a barycentric weight table across coordinates](uniform-splines.md) | `example-vector-barycentric` |
| [Draw Laplace noise](law-sampling.md) | `example-laplace-sampler` |
| [Sample a Cauchy law](law-sampling.md) | `example-cauchy-sampler` |
| [Draw from a lognormal law](law-sampling.md) | `example-lognormal-sampler` |
| [Choose a phase and waiting time](law-sampling.md) | `example-hyperexponential-sampler` |
| [Expand an Engel series](alternative-quadrature.md) | `example-engel-expansion` |
| [Recover a Lüroth cylinder](alternative-quadrature.md) | `example-luroth-expansion` |
| [Integrate over the unit square](alternative-quadrature.md) | `example-unit-square` |
| [Estimate a box integral](alternative-quadrature.md) | `example-monte-carlo-box` |
| [Find an ellipse perimeter with RG](elliptic-complements.md) | `example-ellint-rg` |
| [Compute complete and incomplete D](elliptic-complements.md) | `example-ellint-d` |
| [Compare Jacobi zeta across periods](elliptic-complements.md) | `example-jacobi-zeta` |
| [Track the advance of Heuman’s lambda](elliptic-complements.md) | `example-heuman-lambda` |
| [Select a weighted boundary row](weighted-tails.md) | `example-weighted-tail-cut` |
| [Average whole tail observations](weighted-tails.md) | `example-weighted-tail-mean` |
| [Track associated tail columns](weighted-tails.md) | `example-weighted-tail-variates` |
| [Interpolate at the exact requested mass](weighted-tails.md) | `example-coherent-tail` |
| [Convert integers to floating point](float-conversion.md) | `example-integer-to-float` |
| [Check floating-point narrowing](float-conversion.md) | `example-float-narrowing` |
| [Choose exact or saturating casts](float-conversion.md) | `example-float-cast-mode` |
| [Inspect active conversion lanes](float-conversion.md) | `example-float-cast-lanes` |
| [Address a tile with signed coordinates](indexed-tensor.md) | `example-indexed-tensor` |
| [Reverse a tensor axis](indexed-tensor.md) | `example-reversed-tensor` |
| [Take a signed tensor slice](indexed-tensor.md) | `example-signed-tensor-slice` |
| [Borrow a plane from a tensor](indexed-tensor.md) | `example-tensor-plane` |
| [Delete a row and column for an exact minor](exact-matrix.md) | `example-exact-minor` |
| [Expand a determinant by cofactors](exact-matrix.md) | `example-exact-cofactors` |
| [Compute an adjugate with its determinant](exact-matrix.md) | `example-exact-adjugate` |
| [Invert an integer matrix over the rationals](exact-matrix.md) | `example-exact-inverse` |
| [Reuse a histogram matching map](intensity.md) | `example-histogram-match` |
| [Match BGRA to an RGB reference](intensity.md) | `example-color-histogram-match` |
| [Limit contrast with an integer cap](intensity.md) | `example-clipped-histogram` |
| [Interpolate local equalizers](intensity.md) | `example-adaptive-equalization` |
| [Coordinate and mixed seeds](mixed-jet.md) | `example-mixed-jet` |
| [Product and quotient rules](mixed-jet.md) | `example-mixed-product` |
| [Composition with a cubic](mixed-jet.md) | `example-mixed-composition` |
| [Hessian batches](mixed-jet.md) | `example-jet-hessian` |
| [Exponential decay](interval-elementary.md) | `example-interval-exp` |
| [Log likelihood](interval-elementary.md) | `example-interval-log` |
| [Sine extrema](interval-elementary.md) | `example-interval-sin` |
| [Horizontal reach](interval-elementary.md) | `example-interval-cos` |
| [Classify mixed coordinates](mixed-histogram.md) | `example-mixed-axes` |
| [Count with per-axis flow flags](mixed-histogram.md) | `example-mixed-histogram` |
| [Account for discarded histogram bins](mixed-histogram.md) | `example-mixed-slice` |
| [Reorder and project mixed histograms](mixed-histogram.md) | `example-mixed-projection` |
| [Signed 128-bit strings](integer-text.md) | `example-signed-128-text` |
| [Unsigned 128-bit strings](integer-text.md) | `example-unsigned-128-text` |
| [Parsing 128-bit prefixes](integer-text.md) | `example-parse-128` |
| [Bounded 128-bit output](integer-text.md) | `example-format-128` |
| [Signed zeros and diagnostics](decimal-special.md) | `example-decimal-special` |
| [Decimal classification and counts](decimal-special.md) | `example-decimal-classify` |
| [Numeric and total order](decimal-special.md) | `example-decimal-order` |
| [Decimal special arithmetic](decimal-special.md) | `example-decimal-arithmetic` |
| [Application-defined dimensions](custom-dimensions.md) | `example-dimension-system` |
| [Derived dimension algebra](custom-dimensions.md) | `example-dimension-algebra` |
| [Exact unit conversion](custom-dimensions.md) | `example-exact-unit` |
| [Mixed rational quantities](custom-dimensions.md) | `example-mixed-quantity` |
| [Signed sparse diagonals](sparse-transforms.md) | `example-csr-diagonal` |
| [Scale observations by row](sparse-transforms.md) | `example-csr-scale-rows` |
| [Sparse column weights](sparse-transforms.md) | `example-csr-scale-columns` |
| [Apply a transposed sparse matrix](sparse-transforms.md) | `example-csr-transpose-product` |
| [Inspect solved stages](rosenbrock-control.md) | `example-rosenbrock-trial` |
| [Compare error norms](rosenbrock-control.md) | `example-rosenbrock-error` |
| [Control a stiff advance](rosenbrock-control.md) | `example-rosenbrock-control` |
| [Sample the cubic and its slope](rosenbrock-control.md) | `example-rosenbrock-dense` |
| [Combine regions](orthogonal-overlay.md) | `example-orthogonal-union` |
| [Measure an intersection](orthogonal-overlay.md) | `example-orthogonal-intersection` |
| [Subtract a courtyard](orthogonal-overlay.md) | `example-orthogonal-difference` |
| [Compare floor plans](orthogonal-overlay.md) | `example-orthogonal-xor` |
| [Measure spherical distances](spherical-paths.md) | `example-spherical-distance` |
| [Find departure and arrival headings](spherical-paths.md) | `example-spherical-bearing` |
| [Sample a transpacific arc](spherical-paths.md) | `example-spherical-interpolation` |
| [Project onto a short route](spherical-paths.md) | `example-cross-track` |
| [Count hot days](threshold-tails.md) | `example-threshold-tail` |
| [Measure pooled shortfalls](threshold-tails.md) | `example-mean-excess` |
| [Fit an excess model](threshold-tails.md) | `example-tail-fit` |
| [Estimate return levels](threshold-tails.md) | `example-return-level` |
| [Find spectral peaks](fourier-transforms.md) | `example-fft-plan` |
| [Remove a DC component](fourier-transforms.md) | `example-inverse-fft` |
| [Filter alternating noise](fourier-transforms.md) | `example-real-fft` |
| [Multiply polynomials](fourier-transforms.md) | `example-linear-convolution` |
| [Track temperature bins](growing-histograms.md) | `example-growing-integer` |
| [Grow a latency grid](growing-histograms.md) | `example-growing-regular` |
| [Count event types](growing-histograms.md) | `example-growing-category` |
| [Rebase an index after growth](growing-histograms.md) | `example-batch-growth` |
| [Simulate biased sensor energy](noncentral-samplers.md) | `example-noncentral-chi-squared-sampler` |
| [Estimate F exceedances](noncentral-samplers.md) | `example-noncentral-f-sampler` |
| [Split signal and background](noncentral-samplers.md) | `example-noncentral-beta-sampler` |
| [Replay shifted Student statistics](noncentral-samplers.md) | `example-noncentral-t-sampler` |
| [Inspect adjacent single-precision values](hex-float.md) | `example-hex-float32` |
| [Inspect a stored tenth](hex-float.md) | `example-hex-float64` |
| [Write a bounded hexadecimal field](hex-float.md) | `example-format-hex-float` |
| [Parse two precisions](hex-float.md) | `example-parse-hex-float` |
| [Read signed Sobel planes](image-derivatives.md) | `example-sobel-gradient` |
| [Recover quadratic curvature](image-derivatives.md) | `example-sobel-hessian` |
| [Measure saddle curvature](image-derivatives.md) | `example-hessian-response` |
| [Compare an edge with a corner](image-derivatives.md) | `example-harris-response` |
| [Enclose positive and negative sinh](interval-hyperbolic.md) | `example-interval-sinh` |
| [Include the interior cosh minimum](interval-hyperbolic.md) | `example-interval-cosh` |
| [Bound a saturated tanh](interval-hyperbolic.md) | `example-interval-tanh` |
| [Enclose radian angles](interval-hyperbolic.md) | `example-interval-atan` |
| [Compose image maps](image-sampling.md) | `example-image-affine` |
| [Inspect a half-pixel tie](image-sampling.md) | `example-nearest-gray` |
| [Keep a fractional intensity](image-sampling.md) | `example-bilinear-gray` |
| [Rotate a grayscale image](image-sampling.md) | `example-resample-gray` |
| [Cancel an overwide signed product](wide-products.md) | `example-signed-multiply-add` |
| [Compute two large row offsets](wide-products.md) | `example-unsigned-multiply-add` |
| [Scale a signed word with ties to even](wide-products.md) | `example-signed-product-division` |
| [Retain the adjustment on an unsigned ratio](wide-products.md) | `example-unsigned-product-division` |
| [Bound the delivery rate from below](binomial-inference.md) | `example-binomial-lower-bound` |
| [Bound a defect rate after zero defects](binomial-inference.md) | `example-binomial-upper-bound` |
| [Find an exact central interval](binomial-inference.md) | `example-binomial-interval` |
| [Test a batch of null probabilities](binomial-inference.md) | `example-binomial-test` |
| [Solve a unit lower triangle](csr-solve.md) | `example-csr-lower-solve` |
| [Back-substitute an upper triangle](csr-solve.md) | `example-csr-upper-solve` |
| [Solve the transposed system](csr-solve.md) | `example-csr-transpose-solve` |
| [Solve five columns at once](csr-solve.md) | `example-csr-batch-solve` |
| [Smooth across a periodic seam](circular-transforms.md) | `example-circular-convolution` |
| [Recover a periodic delay](circular-transforms.md) | `example-circular-correlation` |
| [Match a finite template](circular-transforms.md) | `example-linear-correlation` |
| [Separate DC and Nyquist energy](circular-transforms.md) | `example-energy-spectrum` |
| [Group hours into six-hour blocks](mixed-transforms.md) | `example-mixed-coarsen` |
| [Count a trailing partial group](mixed-transforms.md) | `example-mixed-rebin` |
| [Transfer to channel-major storage](mixed-transforms.md) | `example-mixed-permutation` |
| [Merge two independent shards](mixed-transforms.md) | `example-mixed-merge` |
| [Own an exact temperature point](affine-units.md) | `example-affine-unit` |
| [Convert absolute readings](affine-units.md) | `example-affine-conversion` |
| [Subtract two survey points](affine-units.md) | `example-point-difference` |
| [Translate a survey point](affine-units.md) | `example-point-translation` |
| [Map a dateline crossing](spherical-projections.md) | `example-mercator` |
| [Recover a geographic grid](spherical-projections.md) | `example-inverse-mercator` |
| [Place a station on a polar chart](spherical-projections.md) | `example-stereographic` |
| [Invert a polar chart](spherical-projections.md) | `example-inverse-stereographic` |
| [Inspect low and detail bands](haar.md) | `example-haar-analysis` |
| [Reconstruct edited Haar bands](haar.md) | `example-haar-synthesis` |
| [Borrow a multilevel approximation](haar.md) | `example-haar-pyramid` |
| [Filter small changes](haar.md) | `example-haar-threshold` |
| [Average multiplicative growth](positive-means.md) | `example-geometric-mean` |
| [Average equal-distance speeds](positive-means.md) | `example-harmonic-mean` |
| [Annualize unequal durations](positive-means.md) | `example-weighted-geometric-mean` |
| [Average unequal-distance speeds](positive-means.md) | `example-weighted-harmonic-mean` |
| [Remove a bright speck](gray-morphology.md) | `example-gray-opening` |
| [Move by a signed binary64 count](float-steps.md) | `example-float-advance` |
| [Count representable steps exactly](float-steps.md) | `example-float-distance` |
| [Find the spacing at a magnitude](float-steps.md) | `example-float-spacing` |
| [Measure relative and epsilon differences](float-steps.md) | `example-relative-difference` |
| [Assemble a compressed vector](sparse-vector.md) | `example-sparse-vector` |
| [Subtract sparse vectors with different supports](sparse-vector.md) | `example-sparse-scaled-add` |
| [Keep the residual of a sparse dot product](sparse-vector.md) | `example-sparse-dot` |
| [Form a wide sparse outer product](sparse-vector.md) | `example-sparse-outer` |
| [Draw counts](count-sampling.md) | `example-poisson-sampler` |
| [Draw a positive amount](gamma-sampling.md) | `example-gamma-sampler` |
| [Simulate a lifetime](tail-sampling.md) | `example-weibull-sampler` |
| [Find a byte pattern](byte-regex.md) | `example-regex-search` |
| [Read an ISO timestamp](civil-time.md) | `example-iso-timestamp` |
| [Check a quantity’s dimensions](si-units.md) | `example-si-quantity` |
| [Reuse a byte buffer](block-pools.md) | `example-chunk-pool` |
| [Share identical labels](block-pools.md) | `example-flyweight` |
| [Deliver ordered events](event-signal.md) | `example-event-signal` |

<details>
<summary>Searching, sorting and statistics</summary>

[Inclusive and exclusive scans](scan.md) share the range-query monoid
policies. Run `pixi run example-scan` to turn batch lengths into offsets.
Use [lazy ranges](lazy-ranges.md) to feed a filtered transform straight
into a scan. Try `pixi run example-transformed` or `pixi run example-zip-view`.

[Stable integer sorting](integer-sort.md) handles UInt32 and Int32 keys.
Run `pixi run example-integer-sort` for a projected record example.

[RunningStats](statistics.md) tracks mean and variance in constant space.
Run `pixi run example-statistics` for a solver that summarizes every evaluation.
[Paired covariance, weighted observations, rolling variance and P²](streaming-summaries.md)
support independent SIMD lanes. Try `pixi run example-paired-stats`,
`pixi run example-weighted-stats`, `pixi run example-rolling-variance` and
`pixi run example-p-square-quantile`.

[Sorted span searches](bounds.md) return lower, upper and equal-range
offsets. Run `pixi run example-bounds` to find events by timestamp.

[Order statistics and smallest-k selection](selection.md) work in place.
Run `pixi run example-selection` for the fastest ten of a million samples.

[Sorted set operations](sorted-sets.md) preserve duplicate counts.
Run `pixi run example-sorted-sets` for postings and event reconciliation.

[Horspool byte search](horspool.md) falls back to KMP on long near misses.
Run `pixi run example-horspool` for binary and UTF-8 searches.

[Checked binary fields](endian.md) support either byte order at every
whole-byte width from 16 through 64 bits.
Run `pixi run example-endian` to update a length-prefixed record.
[Integer prefixes](integer-text.md) report where the next field begins.
Use `pixi run example-integer-parse` to read a number and
`pixi run example-integer-format` to write it into caller storage.
[Hex](hex-codec.md) turns bytes into ASCII pairs. A
[trimmed span](ascii-trim.md) borrows the original field.

[Streaming CRC](crc.md) supports incremental bytes and independent
records. Run `pixi run example-crc`. [Bulk MT19937](mt19937-bulk.md)
fills a span with the same stream as consecutive scalar draws.
Run `pixi run example-mt19937-bulk`.

[`RegularHistogram`](histogram.md) counts Float64 readings with checked
UInt64 bins, explicit flows and scalar or SIMD bulk fills. Run
`pixi run example-histogram` to convert frequencies into group offsets.

`KMPPattern[T]` and `KMPStringPattern` provide reusable compiled sequence/UTF-8
matching, including overlapping matches and explicit empty-pattern semantics.
See the [KMP contract](kmp.md); run `pixi run example-kmp`.

</details>

<details>
<summary>Queues, vectors and associative containers</summary>

`PriorityQueue[T,before]` adds custom priority ordering over stdlib `BinaryHeap`;
`BoundedQueue[T]` adds fixed-capacity, rejecting FIFO semantics over stdlib
`Deque`. Their [contracts](queue-adapters.md) explain the stdlib overlap
and storage guarantees. Use stdlib directly for ordinary max-heaps and evicting
bounded deques. Run `pixi run example-queue-adapters`.

[`CircularBuffer[T]`](circular-buffer.md) maintains a rolling history.
Append from either end to recover an evicted value, or borrow the history
as two ordered spans. Run `pixi run example-circular-buffer`.

[`StaticVector[T,N]`](static-vector.md) keeps a fixed inline capacity,
supports insertion and indexed removal, and returns a rejected value from
`try_append`. Run `pixi run example-static-vector`.

`SmallVector[T,N]` provides owning inline storage with heap spill, checked
indexing, amortized append, and move-only element support. See the
[contract](small-vector.md), or run `pixi run example-small-vector`.

`FlatSet[T]` and `FlatMap[K,V]` provide sorted owning flat collections with
O(log(n+1)) lookup and O(n+1) worst-case insertion/removal. Duplicate keys
preserve the original representative; queries return owned copies. See the
[contract and validation](flat-containers.md), and run
`pixi run example-flat-containers` or `pixi run test-flat-containers`.

`HashMap[K,V]` and `HashSet[K]` provide owning linear-probing
containers with replacement, lookup, deletion, reserve, independent copies, and
owned snapshots. Expected O(1) lookup/removal and amortized insertion require
well-distributed hashing; tombstones and adversarial worst cases are detailed
in the [contract and validation](scalar-hash-containers.md). Run
`pixi run example-hash-containers`. Choose an optional compile-time width
for [SIMD probing](hash-probing.md) with `pixi run example-hash-probing`.
[HashMultiMap](hash-multimap.md) preserves the order of every value
for a key, including duplicates. Run `pixi run example-hash-multimap`.

[`MultiIndex[Job]`](multi-index.md) owns records once, finds them by
unique ID and walks half-open priority ranges in order. Change either key
with checked replacement. Run `pixi run example-multi-index`.

[`BiMap[L,R]`](bimap.md) gives each key one partner and rejects
conflicting insertions or renames. Run
`pixi run example-bimap` to look up names and IDs.

`DAryHeap`, `BinomialHeap`, `FibonacciHeap`, `PairingHeap`, and `SkewHeap`
provide scalar owning priority queues with compile-time ordering, independent
copies, and donor-emptying merge. Node-heap arena transfer makes public merge linear in donor retained storage,
plus algorithm and growth costs. See [heap contracts](heaps.md).
Run `pixi run test-heaps` or `pixi run example-heaps`.

`IndexedPriorityQueue[T]` supports dense IDs, priority changes,
removal, and deterministic minimum extraction. See [the contract](indexed-priority-queue.md)
and run `pixi run example-indexed-priority-queue`.

</details>

<details>
<summary>Trees, ranges, bitsets and spatial queries</summary>

`ByteTrie[T]` adds uncompressed byte-keyed storage, exact lookup, erase,
lexicographic prefix enumeration and longest-prefix matching. See the
[contract](byte-trie.md), `pixi run example-byte-trie` and
`pixi run test-byte-trie`.

`RoaringBitmap` adds compressed UInt32 membership with sparse array and dense
bitmap containers, insertion/removal, union, intersection, and sorted snapshots.
See the [contract](roaring-bitmap.md) and run
`pixi run example-roaring-bitmap` or `pixi run test-roaring-bitmap`.

`LazySegmentTree[A]` supports composable range updates and ordered range queries
in O(log(n+1)); `IntAffineSum` supplies addition, assignment, and scaling.
`SparseTable[M]` provides O(1) static range queries for idempotent monoids, with
O(n log(n+1)) preprocessing/storage. See [contracts](range-queries.md),
`pixi run example-range-updates`, and `pixi run example-static-ranges`.

`BinarySearchTree[T]` provides a generic, unbalanced ordered set: insert, remove,
membership, extrema, and sorted snapshots. Queries/removal take O(h), which can
be O(n); insertion also has amortized buffer-growth costs. See its
[contract and validation](binary-search-tree.md), including a passing
Boost.Intrusive comparison. No performance comparison has been measured yet.

`SplayTree[T]` provides a self-adjusting ordered set with mutating `contains()`
queries. Accesses, insertions, and removals take amortized O(log(n+1)) time,
with O(n+1) worst cases. See its [contract and validation](splay-tree.md).
Run `pixi run test-splay-tree` or `pixi run example-splay-tree`.

`ScapegoatTree[T]` provides read-only ordered lookup with occasional subtree
rebuilding: O(log(n+1)) worst-case lookup and amortized updates, with O(n+1)
worst-case updates. See its [contract and validation](scapegoat-tree.md).
Run `pixi run test-scapegoat-tree` or `pixi run example-scapegoat-tree`.

`Treap[T]` provides an owning ordered set with deterministic seeded priorities,
read-only lookup and iterative rotations. Worst-case operations are O(n+1);
expected logarithmic tree work requires random-priority assumptions. See the
[contract and Boost validation](treap.md). Run `pixi run test-treap` or
`pixi run example-treap`.

`RedBlackTree[T]` provides the same ordered-set API with guaranteed logarithmic
height. Lookup, insertion, and removal take O(log(n+1)) assuming constant-time
key operations and single-node allocation/free. Individually allocated nodes
avoid whole-buffer growth. See its [contract and validation](red-black-tree.md).

`OrderedMap[K,V]` and `OrderedMultiSet[T]` reuse red-black balancing for
logarithmic lookup and single-element updates. Map replacement preserves the
original equivalent key; multiset stores every payload and removes equivalents
in insertion order. Bounds and sorted snapshots return copies. See their
[contracts and validation](ordered-map-multiset.md), including
output-sensitive counting and repeated-removal bounds. Run
`pixi run test-ordered-collections` or `pixi run example-ordered-collections`.

`OrderStatisticTree[T]` adds zero-based `select(k)` and lower-bound `rank(key)`
to the owning red-black ordered-set API. Queries and updates take worst-case
O(log(n+1)); storage is O(n). See its [contract and validation](order-statistic-tree.md).
Run `pixi run example-order-statistic-tree` or `pixi run test-order-statistic-tree`.

`BTree[T, t]` provides the same owning ordered-set API with compile-time minimum
degree `t >= 2`. It stores keys in internal nodes and leaves. Operations visit
O(1 + log_t(n+1)) nodes and use O(t(1 + log_t(n+1))) comparisons/shifts; allocation
and key-copy costs are accounted for separately. See its
[contract and validation](b-tree.md).

`AVLTree[T]` provides owning ordered keys, worst-case logarithmic updates,
nonmutating lookup, and lower/upper bounds. See its [contract](avl-tree.md)
and run `pixi run example-avl-tree`.

`FenwickTree[dtype]` provides fixed-size prefix sums and dense frequency tables
with signed integer arithmetic. Build, copy, reset and snapshots take O(n);
point updates and range queries take O(log(n+1)). See its
[contract and validation](fenwick-tree.md) for half-open ranges and wrapping
arithmetic semantics.

`SegmentTree[M]` provides configurable ordered range aggregates through a
compile-time monoid policy. Build, copy, reset, and storage take O(n); point
replacement and range queries take O(log(n+1)); get and whole-range aggregation
take O(1), assuming constant-cost values and policy operations. See its
[contract and validation](iterative-segment-tree.md). Run
`pixi run example-segment-tree` or `pixi run test-segment-tree`.

`DynamicBitSet` provides runtime-sized dense membership with O(1) bit access
and O(ceil(n/64)) bulk Boolean operations, shifts, and cardinality. See its
[contract and validation](dynamic-bitset.md), including a passing
Boost.DynamicBitset comparison. Run `pixi run example-dynamic-bitset` or
`pixi run test-dynamic-bitset`.

Bitset Boolean operations and cardinality now have opt-in compile-time SIMD
widths: e.g. `count[4]()` and `bit_and[4](other)`. Defaults retain scalar paths.
`intersection_count(other)` counts common bits without allocating a result.
See [the SIMD benchmark and its limits](dynamic-bitset-simd.md); build the
native driver with `pixi run benchmark-dynamic-bitset-build`.

`IntervalSet[T]` joins half-open coverage and supports union, intersection,
difference, and symmetric difference. `IntervalMap[T,P]` combines overlapping
values, splits on assignment/erasure, and joins equal neighbors; its default
policy sums integer contributions and removes zero-valued segments. Both use
sorted scalar storage with O(log(s+1)) point lookup and O(s+1) range mutation.
See [interval algebra](interval-algebra.md) and run
`pixi run example-interval-algebra`.

`IntervalOverlapTree[T]` preserves duplicate records
and supports removal by stable ID. See [the contract](interval-overlap-tree.md)
and run `pixi run example-interval-overlap-tree`.

`BallTree[D, leaf_capacity]` owns a static Float64 point snapshot and provides
nearest, k-nearest, and radius queries with stable input IDs. Its explicitly
[documented upper-distance contract](ball-tree.md) determines radius
boundaries; returned distances are outward-rounded, not correctly rounded norms.
Queries can visit every point. Compile consumers with `--fp-mode contract=off`.

`RTree[T,D,capacity=16]` owns dynamic closed boxes and generic payloads, with
stable IDs, quadratic splits, deletion, intersection and exact nearest-box
queries. Run `pixi run example-rtree-nearest` for `nearest` and `knn`. It passes
native model/invariant tests and a pinned Boost.Geometry comparison. See its
[contract and limits](r-tree.md); run `pixi run example-r-tree`.

Run the BST example alone with `pixi run example-bst` and its tests with
`pixi run test-bst`.
For the B-tree, use `pixi run example-btree`, `pixi run test-btree`, and
`pixi run test-btree-owned`.
For the balanced tree, use `pixi run example-rbtree` and `pixi run test-rbtree`.
For prefix sums, use `pixi run example-fenwick-tree` and `pixi run test-fenwick-tree`.
For spatial queries, use `pixi run example-ball-tree` and `pixi run test-ball-tree`.

</details>

<details>
<summary>Graphs and connectivity</summary>

`DisjointSet` uses union by size with iterative path compression,
O(n) storage, and O(α(n)) amortized merge/connectivity/size operations. Invalid
IDs raise errors; connectivity queries mutate storage to compress paths.

`RollbackDisjointSet` adds reversible connectivity with union by size,
read-only queries, snapshots and rollback. See [the contract](rollback-disjoint-set.md)
and run `pixi run example-rollback-dsu` or `pixi run test-rollback-dsu`.

`AdjacencyListGraph` provides fixed-vertex directed multigraph storage with
amortized O(1) insertion and nonallocating neighbor views. `CSRGraph` owns an
immutable O(V+E) snapshot that preserves outgoing insertion order. See the
[API, invariants, and validation](graph-storage.md). Run
`pixi run test-graph` or the BFS example with `pixi run example-graph`.

`breadth_first_search` returns unweighted distances and parents;
`depth_first_search` returns a complete iterative forest with discovery/finish
order and cycle detection. `topological_order` returns a deterministic DAG
ordering or raises on a cycle. All support both graph types in O(V+E+1) time
and O(V+1) output/auxiliary storage. See [contracts](graph-algorithms.md);
run `pixi run test-graph-algorithms` or `pixi run example-graph-traversal`.

Use [vertex maps](graph-layout.md) to keep application data separate
from graph storage. For a simple undirected graph, `auto_cuthill_mckee`
chooses a start per component and returns an ordering. Measure any
ordering with `graph_bandwidth` or `graph_wavefront`. Try
`pixi run example-graph-wavefront` to compare two choices on a star.

`dijkstra(V, edges, source)` computes directed shortest paths with nonnegative
Int64 weights. `kruskal(V, edges)` returns an undirected minimum spanning forest,
including disconnected graphs and negative weights. Both use `WeightedEdge`
records, return owned results, and check numeric overflow. See the
[contracts and validation](weighted-graph-algorithms.md), and run
`pixi run example-weighted-paths` or `pixi run test-weighted-graph-algorithms`.

`astar(V, edges, source, goal)` finds one checked shortest path and preserves
parallel edge IDs. Pass a consistent heuristic as a fifth argument. See the
[A* contract](astar.md) and run `pixi run example-astar`.

`bellman_ford(V, edges, source)` adds signed Int64 shortest paths and an explicit
source-reachable negative-cycle flag. Its owned result separates reachability
from distance values. See the [contract](weighted-graph-algorithms.md#bellmanford)
and run `pixi run example-bellman-ford` or `pixi run test-bellman-ford`.

`strongly_connected_components(graph)` returns component membership and a
deduplicated condensation DAG with topologically ordered IDs in O(V+E+1).
`TwoSAT(N)` accepts signed one-based literals through `add_clause(a,b)` and
returns an assignment or `None` in O(N+C+1). See the [contract](scc-two-sat.md)
and run `pixi run example-scc-two-sat` or `pixi run test-scc-two-sat`.

`max_flow(V, edges, source, sink)` computes exact Int64 maximum flow and a
minimum-cut certificate using scalar Edmonds–Karp. Results include per-edge flows,
paired residual arcs and the source-side partition. See the
[contract](maximum-flow.md), and run `pixi run example-network-flow` or
`pixi run test-maximum-flow`.

`min_cost_flow(V, edges, source, sink, flow_limit=...)` adds minimum costs
and optional flow limits with nonnegative Int64 `CostEdge` capacities/costs.
It returns owned per-edge flows and paired residual arcs, using successive
shortest paths with potentials and checked result arithmetic. See the
[contract](minimum-cost-flow.md), `pixi run example-minimum-cost-flow`,
and `pixi run test-minimum-cost-flow`.

`hopcroft_karp(left_count, right_count, edges)` returns maximum bipartite
matching pairs, mate arrays and a minimum vertex cover using separate dense
partition IDs. Worst-case O((V+E) sqrt(V)+1) time and O(V+E+1) storage. See the
[contract](bipartite-matching.md), `pixi run test-bipartite-matching`,
and `pixi run example-job-assignment`.

`floyd_warshall` builds all-pairs signed distance tables with separate reachability,
path reconstruction and explicit global negative-cycle behavior. See the
[contract](floyd-warshall.md); run `pixi run test-floyd-warshall` or
`pixi run example-floyd-warshall`.

`BinaryLiftingLCA` and `HeavyLightDecomposition` add validated static forest
queries. `HeavyLightTree[M]` supports ordered path/subtree aggregates and point
assignment using SegmentTree; decomposition ranges also work with FenwickTree.
See the [contract](tree-queries.md), `pixi run test-tree-queries`, and
`pixi run example-tree-paths`.

</details>

<details>
<summary>Optimization and search</summary>

`cma_es` adds seeded, unconstrained full-covariance continuous minimization,
with adaptive step size, strict evaluation budgets and owned best results.
See the [contract](cma-es.md) and run `pixi run example-cma-es`.

`lbfgs` adds unconstrained gradient-based minimization with limited-memory
updates, a strong-Wolfe line search and explicit failure statuses. Supply a
value and gradient through `DifferentiableObjective`; see the
[contract](lbfgs.md) and run `pixi run example-lbfgs`.

`differential_evolution` adds seeded, bounded continuous minimization with
classical DE/rand/1/bin, a strict objective-evaluation budget, specialized
objective types, and owned results. See the [contract](differential-evolution.md)
and run `pixi run example-differential-evolution` for parameter fitting.

`bayesian_optimization` adds budgeted expensive-objective minimization using a
small dense Gaussian process, fixed kernel parameters, expected improvement,
and DE acquisition search. The GP and EI are also reusable independently. See
the [contract](bayesian-optimization.md) and run
`pixi run example-bayesian-optimization`.

`binary_genetic_algorithm` adds seeded subset optimization over DynamicBitSet
with tournament selection, crossover, mutation and elitism. See the
[contract](binary-genetic-algorithm.md) and run
`pixi run example-subset-selection`.

`simulated_annealing` adds seeded minimization over generic candidates and
user-defined neighborhoods, with geometric cooling and a strict evaluation
budget. See the [contract](simulated-annealing.md) and run
`pixi run example-simulated-annealing` for a job-permutation example.

`nsga_iii` adds scalar fixed-reference many-objective selection using the
`NSGAProblem` genome/variation interface. `nsga_iii_select` exposes survivor
indices independently. See [normalization, niching, and limits](nsga-iii.md);
run `pixi run test-nsga-iii` and `pixi run example-nsga-iii`.

`compact_genetic_algorithm` adds a scalar estimation-of-distribution minimizer
for bitsets, with an explicit seed, exact evaluation budget and an owned
probability-model snapshot. For dimension D it uses O(D+1) storage without
an explicit population. See [the contract](compact-genetic-algorithm.md); run
`pixi run test-compact-genetic-algorithm` or
`pixi run example-compact-genetic-algorithm`.

NEAT network genomes and operators are available separately from selection:
shared innovations, structural mutations, homologous crossover, compatibility
and species grouping, plus synchronous recurrent execution. See the
[NEAT contract](neat.md); `pixi run example-neat` combines genome variation
with NSGA-II. Species-based reproduction scheduling remains separate.

MAP-Elites adds a generic behavioral grid archive and seeded quality-diversity
search. It retains the best candidate in each occupied cell, supports maximizing
or minimizing fitness, and samples parents uniformly across occupied cells.
Run `pixi run example-map-elites-neat` to evolve structurally varying NEAT
networks grouped by their responses to two inputs. See the
[MAP-Elites API and bounds](map-elites.md); run `pixi run test-map-elites`
for archive, independent-model, and NEAT integration tests.

Expression-tree **genetic programming** supports symbolic regression with
seeded evolution, subtree crossover/mutation and bounded tree growth.
See the [API contract](genetic-programming.md) and run
`pixi run example-symbolic-regression` (`pixi run test-genetic-programming`
for its native tests).

`moea_d` adds scalar multiobjective optimization through Tchebycheff decomposition
and neighboring subproblems, using the same `NSGAProblem` genome/variation
interface. See [contracts and numerical limits](moea-d.md);
run `pixi run test-moea-d` and `pixi run example-moea-d`.

`monte_carlo_tree_search` adds bounded, seeded UCT for deterministic sequential
planning and two-player games, with generic state/action types and max/min turns.
See the [contract](monte-carlo-tree-search.md); run `pixi run test-mcts`
and `pixi run example-take-away` for a game-search example.

</details>
