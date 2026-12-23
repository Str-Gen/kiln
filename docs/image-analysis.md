# Image analysis

[Source](../src/datastructures/image_analysis.mojo) ·
[example](../examples/image_analysis.mojo) ·
[tests](../tests/test_image_analysis.mojo) ·
[driver](../benchmarks/image_analysis.mojo)

Run `pixi run test-image-analysis` and `pixi run example-image-analysis`.
All image inputs are borrowed [grayscale windows](raster.md) with
signed row strides. Returned images are owned, row-major and
unmodified by later input writes. Empty axes yield no pixels.

## C121 · Histogram equalization

`equalize_histogram(image)` maps each sample v to
⌊255·count(pixel≤v)/N⌋ for N pixels. Use the full empirical
cumulative distribution including the first occupied value.
A constant image becomes all 255, including a constant black
image. Ignore padding, retain neither the source nor a borrow,
and return a new packed byte list with the same logical shape.

C117 guarantees disjoint rows within a single addressable span,
so N=width·height≤Int.max. The table counts each logical sample
exactly once. Its prefix through v therefore counts all values
at most v, is nondecreasing and never exceeds N. Compute 255
times that number in UInt128 before integer division. Map each
pixel through the resulting byte table. Empty axes bypass the
histogram, even for an unused extent of Int.max.

The two passes and 256 bins take O(N+256) time and constant
scratch (2,048 count bytes and 256 mapping bytes on 64-bit
hosts), plus N bytes of output. There is no per-row allocation.
The independent tests count values ≤v directly on all 330
histograms of at most seven samples from {0,127,128,255}.
Check monotonicity on all pairs, every byte as a constant and
a complete descending ramp. Reverse and pad 63 more layouts.
Use the pinned List and Span APIs for comparison and clear the
backing list before inspecting snapshots.

### Intel measurements

Tables in this chapter show median ns per call (MAD) on Intel
CPU 3, seven batches after two warmups under the [Horizon
protocol](horizon.md#verification-method). Check complete
outputs before timing. Vary the window between calls, include
output allocation and destruction, and consume results. Memory
figures count buffer payload without allocator overhead. AMD
verification after the reimage is pending.

[Boost.GIL](references.md#c121--histogram-equalization) and
Kiln agreed on 22,860 bytes for the power-of-two areas and on
all 15 workload checksums. The native median was lower in each
group. At the largest width the packed output is 262,144 bytes.
Constant pixels made the native pass slower than the ramp there.
The smallest fixtures showed variability, including a lower
median at width 16 than at width 1. Avoid extrapolating these
measurements to arbitrary image sizes.

| Input | Width | Kiln | Boost.GIL |
|---|---:|---:|---:|
| Ramp | 1 | 1.58e+03 (1.7) | 1.33e+04 (2.4e+02) |
| Constant | 1 | 1.36e+03 (2.2e+02) | 1.25e+04 (59) |
| Four levels, reversed | 1 | 884 (51) | 1.26e+04 (57) |
| Ramp | 128 | 1.46e+03 (8) | 6.18e+04 (1.1e+02) |
| Constant | 128 | 3.6e+03 (3.6) | 5.04e+04 (2.6e+02) |
| Four levels, reversed | 128 | 1.81e+03 (14) | 6.22e+04 (1.4e+02) |
| Ramp | 16384 | 1.05e+05 (88) | 4.26e+06 (2.3e+04) |
| Constant | 16384 | 3.92e+05 (8.4e+03) | 2.79e+06 (3.5e+04) |
| Four levels, reversed | 16384 | 1.51e+05 (1.8e+03) | 4.45e+06 (6.3e+03) |

## C122 · Automatic binary threshold

`otsu_threshold(image)` returns the smallest UInt8 cut maximizing
between-class variance for the split ≤cut versus >cut. Consider
only splits with both classes nonempty. Return an empty Optional
for an empty or constant image. `binary_threshold(image,cut)`
returns a new packed mask using 255 strictly above cut, 0 otherwise.
The mask operation works on constant and empty images too.

`otsu_from_histogram(counts)` accepts 256 nonnegative Int counts
whose sum must fit Int. Return the same Optional without requiring
a materialized image. Reject malformed counts before producing a
cut. No operation changes or retains an input.

### Exact comparison

For a class of a samples, sum s and mean m=s/a, its contribution
to the weighted mean square of class means is am²=s²/a. Subtract
the same overall moment from every candidate and divide by the
same image size to get between-class variance. Thus maximizing
s₁²/a+s₂²/b gives exactly the desired cut. Visit occupied levels
in increasing order while their prefix leaves a nonempty right
class. Empty levels repeat the previous partition. Replace the
best score only on strict improvement.

Avoid the potentially 142-bit square of a byte sum. For s=qa+r
use s²/a=q(s+r)+r²/a. Here q≤255, s<2⁷¹ and r²<2¹²⁶ for
64-bit counts. Divide r² by a. Keep the integer quotient and
combine the two remainders over the product ab. Each scaled
remainder is below ab≤N²/4, so their sum fits UInt128. Carry
at most one into the integer part. Compare the resulting
proper fractions by successive quotient and remainder. If
quotients agree and neither remainder is zero, invert both
remainders as fractions and reverse the comparison. A zero
remainder resolves equality or the strict order. This Euclidean
descent terminates with strictly decreasing positive denominators.
No cross product of the two large fractions is required.

At most 255 scores are examined. With fixed 128-bit arithmetic
the bound is O(N+256) work and 256 Int counts plus constant
scratch. In a variable-word analysis each fraction comparison
uses O(log(N+1)) divisions. The mask takes one separate O(N+1)
pass and N output bytes.

Enumerate all 4,096 length-six words over {0,1,2,255} and check
every possible cut. The independent model minimizes within-class
scatter. For each class it sums squared differences over unordered
pairs and divides by class size, equivalent to summing squared
deviations from the mean. Test a long gap, equal optima at
different partitions, degenerate inputs, malformed histograms
and counts summing to Int.max. With three equally spaced levels
the cheapest merge includes the lighter outer bin. A one-count
difference at roughly 3×10¹⁸ exercises the exact fraction logic.

An [exact integer comparison](references.md#c122--exact-histogram-scores)
on Intel also agreed on 2,258 large histograms. For equally
spaced levels and counts a,b,c the two within-class costs,
in units of the squared spacing, are bc/(b+c) and ab/(a+b).
Their difference is b²(c−a)/((b+c)(a+b)). With b=1 and
outer counts near 2⁶² differing by one, the cost gap can be
as small as about 2⁻¹²⁴. Include both directions and ties.
The arbitrary-precision reference check remains pending on AMD.

### Optional SIMD mask

Keep the scalar call as the default. `binary_threshold[w]` also
accepts a positive power-of-two lane count. Allocate the same
zero-initialized output in both paths. At each row, let b be
the largest multiple of w no greater than the row length.
Full unaligned byte loads cover [0,b) exactly once. An unsigned
comparison selects 255 or zero independently in each lane. Stores
cover the matching packed row, disjoint from the borrowed input.
Scalar code starts at b and handles any tail. Empty inputs
exit before pointer access. For fixed width the allocation,
complete blocks and tail take O(1+N) time and constant scratch.

Test widths 2,8,16,32,64 and the target byte lane count against
the scalar baseline and direct byte comparisons. Check seven
cuts including 0,127,128 and 255, all row lengths from zero
through twice the largest tested width plus one, both stride
signs and an unaligned start. Also scale 496 small histograms
up to a multiple of their size just below or at Int.max.
Use lengths 2…32, sixteen words each, starting at state 807
and replacing state by (109·state+11) mod 65521 per pixel.
The pixel is state mod 256. Scaling by ⌊Int.max/n⌋ leaves every
partition in the same relative order. Compare the chosen cut
to the pairwise oracle on the unscaled word.

### Comparison and rounding differences

The Intel [Boost.GIL comparison](references.md#c122--otsu-and-fixed-thresholds)
matched the strict fixed cut on all 65,536 byte and threshold
pairs. Automatic masks **differed in 2,130 of 12,276 cases**.
GIL performs both integer divisions before converting the class
means to double. It matched an independent truncated-mean model
in every case. Kiln matched exact integer cross products in every
case. The three domains in the reference procedure yielded 1,620,
330 and 180 different masks respectively.

For [0,1,2], exact scores tie at cuts 0 and 1, so Kiln returns 0.
The two masks are [0,255,255] and [0,0,255] respectively. For
[2,1,0,0,0,0], the exact optimum at 0 is strict. GIL again
selects 1. Keep both examples as regressions. Time automatic
thresholding only on the two-level images where both class
means are integral. The complete native path had lower medians
in all five such groups. Selection alone at width 16,384 took
193,990 ns (MAD 33).

All 44 paired external checksums agreed, including 39 fixed-cut
groups. C121 checksums repeated. The pinned compiler rejected
width 3. On this Intel target the 32-lane path agreed with the
scalar checksums and had lower medians for the 30 groups with
at least one full vector per row. It lost all nine groups with
shorter rows. At width 63 the 31-byte tail takes much of the
time saved on the full block. Keep explicit SIMD available
for wide rows and the scalar call as the default. GIL had
lower medians than the scalar fixed cut in 38 of 39 groups.
The SIMD column covers the fixed cut only.

| Input | Width | Scalar | SIMD 32 | Boost.GIL |
|---|---:|---:|---:|---:|
| Ramp | 1 | 27.5 (0.059) | 56 (0.17) | 27.8 (0.029) |
| Otsu and mask | 1 | 258 (9.4) | — | 956 (0.16) |
| Ramp | 16 | 91.5 (2.6) | 201 (2.9) | 22.9 (0.01) |
| Ramp | 31 | 133 (0.11) | 307 (0.43) | 43.6 (0.09) |
| Ramp | 32 | 137 (0.42) | 36.4 (0.098) | 13.4 (0.0088) |
| Ramp | 33 | 140 (0.13) | 54.8 (0.1) | 29 (0.054) |
| Four levels, reversed | 33 | 141 (0.11) | 57 (0.28) | 29.1 (0.021) |
| Ramp | 63 | 334 (0.11) | 309 (0.35) | 47 (0.046) |
| Ramp | 64 | 339 (0.11) | 40.3 (0.041) | 22.5 (0.027) |
| Ramp | 65 | 340 (0.81) | 57.7 (0.18) | 37.2 (0.095) |
| Ramp | 128 | 600 (0.18) | 57.3 (0.22) | 41.9 (0.059) |
| Otsu and mask | 128 | 2.26e+03 (2.2) | — | 3.17e+03 (2) |
| Ramp | 257 | 974 (6.4) | 92.8 (0.2) | 78.9 (0.055) |
| Ramp | 4097 | 1.38e+04 (4.7) | 1.87e+03 (8.7) | 2.37e+03 (1.9) |
| Ramp | 16384 | 5.61e+04 (4e+02) | 7.08e+03 (1.7e+02) | 7.86e+03 (1.4e+02) |
| Constant | 16384 | 5.64e+04 (1.9e+02) | 7.2e+03 (4.5e+02) | 9.7e+03 (1.4e+02) |
| Four levels, reversed | 16384 | 5.6e+04 (95) | 7.24e+03 (2.6e+02) | 7.57e+03 (91) |
| Otsu and mask | 16384 | 2.51e+05 (1.3e+03) | — | 2.65e+05 (1.1e+03) |

## C123 · Rectangular erosion and dilation

`gray_erosion(image,width,height)` and
`gray_dilation(image,width,height)` return packed images of
the same logical size, using respectively the minimum and maximum
inside the clipped window. Require positive window dimensions even
for empty inputs. Along either axis the offsets for size k are
−⌊k/2⌋ through k−1−⌊k/2⌋. Both operations take the extra sample
on the lower-coordinate side for even k. Ignore exterior samples.
Every nonempty output window therefore contains its center.
Reject an unrepresentable temporary size. Preserve the source.

### Work and storage

Use the [C93 deque invariant](rolling.md#c93--earliest-extrema)
once per axis. The clipped endpoints only move forward. Expire
indices left of the current start. Insert each new position after
discarding strictly worse candidates at the tail. A discarded
value can never improve an answer since its replacement is better
and expires no sooner. Keep ties in order. The head therefore
gives the earliest active optimum. Row extrema followed by column
extrema give the extremum of the Cartesian product of both ranges.

Use indices into borrowed samples or the packed temporary instead
of copying stream points. Reuse an index buffer for both passes.
Clip each side length before adding to a coordinate. This also
handles Int.max windows. A line of m entries performs m insertions,
at most m removals and fewer than 2m value comparisons. One step
may see the whole line. Both passes together use O(N+1) work and
fewer than 4N comparisons on nonempty images. At most min(k,m)
candidates are live per line. Each result owns N bytes. Scratch
takes N bytes for the intermediate and 8·max(w,h) bytes for the
index array on 64-bit machines, or zero for empty axes.

Compare all 56 window dimensions from 1×1 to 8×7 on 42 small
padded, reversed layouts against explicit neighborhoods. Check
complement duality on a 65×33 plateau image for 30 size pairs,
including even windows and axes larger than the image. Include
the identity, full-image extent, negative sizes and empty axes.

On Intel [GIL](references.md#c123--rectangular-extrema) agreed
on all 72,576 output bytes and all 20 square workload checksums.
Kiln had a lower median on each. At width 16,384, dilation with
a 7×7 window took more than twice as long as 7×7 erosion in
this run. The separate reversed 31×3 case took 4.81e+06
(4.4e+04) ns for erosion and 5.02e+06 (8.4e+03) for dilation.
At that size each call uses 262,144 output bytes, the same
again for the intermediate and 131,072 bytes of index storage.
At most 31 horizontal candidates and three vertical candidates
are needed per line in the reversed fixture.

| Operation | Width | Kiln | Boost.GIL |
|---|---:|---:|---:|
| Erode 3×3 | 1 | 132 (0.79) | 501 (0.72) |
| Dilate 3×3 | 1 | 138 (1.7) | 503 (3) |
| Erode 7×7 | 1 | 126 (0.85) | 1.33e+03 (2.1) |
| Dilate 7×7 | 1 | 145 (0.86) | 1.32e+03 (2.2) |
| Erode 3×3 | 128 | 7.46e+03 (15) | 3.85e+04 (1.2e+02) |
| Dilate 3×3 | 128 | 8.35e+03 (20) | 3.7e+04 (2.3e+02) |
| Erode 7×7 | 128 | 8.29e+03 (20) | 1.93e+05 (2.2e+02) |
| Dilate 7×7 | 128 | 7.85e+03 (15) | 1.88e+05 (2e+03) |
| Erode 3×3 | 16384 | 2.27e+06 (2.2e+04) | 5.2e+06 (1.3e+04) |
| Dilate 3×3 | 16384 | 2.39e+06 (1.6e+04) | 5.01e+06 (9.8e+03) |
| Erode 7×7 | 16384 | 2.33e+06 (1.3e+04) | 2.49e+07 (2.4e+04) |
| Dilate 7×7 | 16384 | 5.09e+06 (1.3e+04) | 2.37e+07 (2e+04) |

## C124 · Squared Euclidean distance

`squared_distance_transform(mask)` treats zero as background
and every nonzero byte as a seed. This accepts both 0/1 grids
and C122 masks. Return a new packed List of Int values, the
minimum of (x−i)²+(y−j)² over all seeds (i,j). A seed has
distance zero. Equidistant seeds give the same distance.

Empty axes give an empty result. For a nonempty grid with no
seeds raise `ImageError.no_seeds()`, or select
`empty=NoSeeds.infinity` to fill with Int.max. Reject dimensions
whose longest squared diagonal could reach the sentinel, or whose
temporary or result byte counts cannot be represented. Keep the
input unchanged on all paths.

### Integral lower envelope

Sweep each column from both ends. The smaller squared gap to
the preceding and following seed is the least vertical cost
f(q) for column q. A column with no seeds stays at infinity.
If any seed exists, every row now has at least one finite site.
The remaining problem on each row is to minimize f(q)+(x−q)²
over those sites. This minimizes over all seeds by separating
the two squared coordinate differences.

Process sites from left to right. For q>p the new site wins
strictly when 2(q−p)x exceeds f(q)+q²−f(p)−p². Use zero for
a negative difference and one plus the floor of the quotient
otherwise. This gives the first winning integer, retaining the
earlier site on ties. Pop the old site when the new one wins
by its own start. It no longer owns any part of the envelope.
Discard a new site whose start lies beyond the row. The surviving
starts increase strictly. Move a single cursor as x increases.
Store each site's vertical cost before overwriting the row.

Compute the bound (w−1)²+(h−1)² in UInt128. If accepted, all
intercepts, final distances and signed differences fit Int.
The denominator and the one-past crossing also fit because
q−p≤√Int.max and the denominator is at least two. Never add
to the sentinel. Every site is pushed at most once and popped
at most once. With N pixels the total work is O(N+1) including
at most N site insertions. The output doubles as a vertical
cost buffer of 8N bytes. One reusable list takes at most 24w
payload bytes for w sites, independent of seed density.

Exhaust every binary mask at widths 1…4 and heights 1…3,
checking every pixel against all seeds. Reverse rows, pad
with active bytes and inspect all guards. Include a three-way
tie, mixed 1 and 255 seeds, empty masks and 31×13 fixtures
at five densities. A single endpoint seed on each orientation
of a 65,539-pixel line checks distances above 32-bit range.
Also transpose a 65,539×3 grid with one seed per row at
columns 0, 65,538 and 21,846. Compare both orientations to
all three candidates at every location. This forces horizontal
intercepts and vertical costs above 2³² and tests intersections
far outside the short axis.

On Intel [GIL](references.md#c124--squared-euclidean-distance)
agreed on all 58,785 results after conversion from floating
distances and separate validation of the seedless sentinels.
This covers 5,050 small masks and the five larger grids.
The difference in output types rules out a direct timing
comparison.

For 16 rows of width 16,384, the packed distance list uses
2,097,152 bytes. The envelope reserves 393,216 bytes at that
width even with just one finite site per row. An all-seed
mask attains the upper bound of one site per column. The
density and stride vary together in the timings, so the
difference between columns cannot isolate either effect.

| Width | One seed | Grid | Checkerboard |
|---:|---:|---:|---:|
| 1 | 101 (0.24) | 102 (0.25) | 102 (0.29) |
| 16 | 813 (1.3) | 915 (0.42) | 1.61e+03 (24) |
| 128 | 6.68e+03 (6.9) | 7.33e+03 (8.2) | 1.2e+04 (6.3) |
| 1024 | 5.83e+04 (1.4e+02) | 6.35e+04 (1.7e+02) | 1.01e+05 (1.7e+02) |
| 16384 | 2.35e+06 (1.9e+03) | 2.49e+06 (2.1e+03) | 3.88e+06 (9.8e+02) |

## Transformed rasters and masks

A second check of the [raster operations](raster.md) and this
chapter uses the final package on Intel with and without
AddressSanitizer. Test every combination of horizontal flip,
vertical flip and transpose, in that order. Use two physical
layouts per transformation. Surround the image with a one-pixel
border. Leave three additional bytes at each end of the buffer.
Use either three padding bytes and forward rows or 257 padding
bytes and backward rows. Set all guards to 239.

| Source | Destination | Exact Otsu cut | Foreground cells |
|---|---|---:|---:|
| 1×65 | 191×1 | None | 0 |
| 64×1 | 1×127 | None | 0 |
| 17×16 | 31×33 | 83 | 4 |
| 63×65 | 128×64 | 72 | 32 |
| 127×129 | 193×191 | 63 | 157 |

In original coordinates use 255 if 29 divides x and 17 divides
y. Otherwise use (5x+13y+7xy) mod 16. In a borrowed window
check horizontal [2,−3,1] and vertical [3,0,−1,2,−2] convolution
against all 15 direct products with reflected neighbors. Flip
and transpose the filters with the image. Compare the resized
window against integer tent weights, including copies of the
endpoints at virtual index −1 and one past the last index.
Check the input and guards before clearing the source.

Compare every destination pixel in original coordinates.
Count values ≤ each byte for the global equalization map.
At each cut, let a be the count of pixels at or below it
and t their sum. For N pixels with sum S, maximize
(Nt−aS)²/(a(N−a)) over nonempty splits by cross multiplication.
The products are bounded by 255²N⁶, below 2¹²⁷ for these sizes.
Use 127 when there is no split. Compare scalar and width-64
masks, enumerate distances to all seeds, and require `Int.max`
with the infinity policy on seedless images. Scan every clipped
3×5 neighborhood to verify sums, erosion and dilation, swapping
the dimensions on transpose.

Both builds agreed on all 80 layouts. Each checked 334,064
convolution values and 742,336 resized pixels. The exhaustive
distance model used 6,053,727 pixel and seed pairs across the
five original images and reused those answers for all layouts.
