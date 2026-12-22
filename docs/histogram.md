# Regular histograms

Run `pixi run example-histogram` to group readings into four bins and compute
starting offsets with `exclusive_scan[IntSum]`. The example omits both flow
counts from the grouped data. `counts_for_scan()` checks the cumulative total
through the final addition before converting to signed offsets.

## Axis and counts

`RegularAxis(bins, low, high)` defines B positive bins on [low, high).
Bounds and their positive difference must be finite Float64 values. The bin
count must fit exactly in the binary64 consecutive integer range (B ≤ 2⁵³)
and B + 2 UInt64 slots must fit in Int bytes. Reject widths smaller than
the largest inward spacing at either endpoint. This conservative resolution
check can reject unevenly spaced grids that still contain B distinct values.
Ordinary allocation failures follow stdlib List.

`index(x)` returns an optional zero-based index. Values below low (including
negative infinity) have no index and count as underflow. Values at or above
high, positive infinity and NaN have no index and count as overflow. The
endpoint tests use x itself. Inside, compute
`min(B - 1, Int(((x - low) / (high - low)) * Float64(B)))` in that order.
An exact integer normalized coordinate starts the bin to its right.
Subtraction, division and multiplication round separately, so a rounded
coordinate can cross a mathematical interior edge, even on a shifted dyadic
grid. Clamping keeps every in-range input in a regular bin. Use ordinary
IEEE binary64 arithmetic with gradual underflow and ordered comparisons.

`RegularHistogram(bins, low, high)` owns a fixed axis and B + 2 initially
zero UInt64 counts. `len` and checked indexing cover the B regular bins.
`underflow()` and `overflow()` expose the other counts. Each successful
`fill(x, count=1)` adds exactly count to one slot or raises before wrapping.
`fill_many(span)` processes unit increments in order. An empty span does
nothing. On overflow the successful prefix stays applied and the failing
element and suffix have no effect. `merge(other)` requires identical bounds
and B, checks every sum before committing any change, and borrows the source.
`reset()` zeroes all slots. Copies own independent storage. No public method
returns a borrow. Updates run on the calling thread.

## Bounds

CLRS fourth edition §8.2 motivates dense counts and prefix offsets. A single
classification uses constant arithmetic and comparisons. A fill does one
checked addition. Each input therefore adds O(1) work, including repeated
destinations, and a batch takes O(n + 1). Axis construction, length and
individual reads take O(1). The histogram stores O(B) words. Construction,
copy, reset, merge and conversion each make a constant number of passes
over the bins for O(B) worst-case work. Copy and conversion return O(B)
owned storage. Merge and reset require constant scratch.

## Bulk fill and measurements

`fill_many[width]` takes a power of two. Width 1 is the scalar default.
For example, import `simd_width_of` from `std.sys` and use
`histogram.fill_many[simd_width_of[Float64]()](Span(readings))` to select
the target width. A full block needs only scalar alignment. The SIMD
classifier masks outliers to low before any integer conversion, clamps
regular lanes and then selects flow slots. Committing increments in order
preserves the prefix on error and counts every hit when lanes coincide.
The remaining elements use the scalar classifier. Scratch is O(width),
with no intermediate index array or worker-local copies of the bins.

Run `pixi run test-histogram`. The suite walks exact dyadic edges, checks
frequencies with stdlib Counter, tests overflow in each lane and compares
unaligned and partitioned fills at widths 1, 2, 4, 8 and the target width.
The [Boost.Histogram trace](references.md#boosthistogram-regular-axis)
records two rounding cases per bin count where endpoint policy matters.

The [CPU protocol](references.md#single-thread-measurements) applies.
Use 64 bins on [0,64), n in 7, 1027, 262147 and three distributions.
For each n and distribution restart seed 20261221. Uniform uses the upper
16 bits of each generator step divided by 1024. Hot uses 0.25 throughout.
Flows alternate 64 and −1 starting with 64. Time
`max(2, 524288 // n)` fills of the same input into one initially zero
histogram per sample. Boost uses `h.fill(values)` and fixed UInt64 storage.
Its bulk fill declares a stack buffer of 16,384 indices (128 KiB here).
The stdlib column times only increments on precomputed integer labels with
all 66 Counter keys present. The dense arrays use 528 bytes of counts,
Counter uses dictionary storage, and the inputs use 8n bytes each.
After timing, sum `count * (trace index + 2)` over all 66 slots.
All weighted sums agreed across engines and widths.

Median ns per observation (min–max), showing the scalar and target widths.
The target selects four lanes on Intel and eight on AMD.

| CPU | n and input | Scalar | Target | Boost | Counter, labels only |
|---|---|---|---|---|---|
| Intel | 7 uniform | 1.89 (1.87–1.90) | 0.90 (0.78–1.09) | 2.41 (2.40–2.44) | 7.80 (7.70–8.99) |
| Intel | 1027 uniform | 0.78 (0.78–0.79) | 0.99 (0.99–1.06) | 2.50 (2.50–2.53) | 17.79 (8.71–18.83) |
| Intel | 262147 uniform | 1.86 (1.86–1.88) | 2.34 (2.28–2.36) | 2.72 (2.71–2.73) | 19.18 (17.65–21.43) |
| Intel | 262147 hot | 2.98 (2.91–3.04) | 3.06 (3.02–3.12) | 4.97 (4.97–4.99) | 18.23 (17.38–20.99) |
| Intel | 262147 flows | 1.50 (1.46–1.63) | 2.37 (2.35–2.46) | 3.36 (3.35–3.38) | 17.74 (17.28–21.10) |
| AMD | 7 uniform | 0.58 (0.57–1.03) | 0.63 (0.62–0.64) | 36.81 (36.77–36.83) | 6.49 (6.49–6.50) |
| AMD | 1027 uniform | 0.68 (0.68–0.82) | 0.34 (0.34–0.35) | 1.18 (1.18–1.19) | 6.53 (6.53–6.54) |
| AMD | 262147 uniform | 0.79 (0.79–0.93) | 0.33 (0.33–0.34) | 1.04 (1.04–1.05) | 6.51 (6.51–6.51) |
| AMD | 262147 hot | 0.63 (0.61–0.83) | 0.36 (0.36–0.37) | 1.03 (1.02–1.03) | 6.11 (6.11–6.12) |
| AMD | 262147 flows | 0.79 (0.75–0.89) | 0.35 (0.33–0.37) | 1.44 (1.44–1.45) | 6.49 (6.48–6.49) |

On the long uniform input, widths 2 and 8 took 1.75 (1.70–1.86) and
1.49 (1.47–1.53) on Intel. Widths 2 and 4 took 0.42 (0.41–0.42)
and 0.50 (0.49–0.50) on AMD. The target-width regression on Intel,
especially for flows where scalar branches skip division entirely, favors
keeping SIMD opt-in. Seven samples fit entirely in the scalar tail at
width 8. Frequency variability and differing batch overhead limit
short-input comparisons.

## Related operations

Group existing regular counts with [RebinnedHistogram](blue1/rebinned_histogram.md).
For integer measurements use [direct-address bins](blue1/integer_histogram.md).
For unequal widths, the [count](blue1/variable_histogram.md),
[weighted](blue1/weighted_histogram.md) and [profile](blue1/profile_histogram.md)
histograms share edge validation and boundary rules. Weighted and
profile observations must be finite.

For pairs of integer coordinates use a [dense grid](blue1/dense_histogram_2d.md)
or a [sparse table of occupied pairs](blue1/sparse_histogram_2d.md).
Both support [projections](blue1/histogram_projection.md) and
[cropping and regrouping](blue1/histogram_crop.md) with explicit
treatment of out-of-range observations.
