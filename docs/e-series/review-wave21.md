# E081–E084 · Orthogonal bases

The [API and invariants](../orthogonal-bases.md) cover the four
classical families and custom recurrence plans. Use the
[orthogonal basis panels](../references.md#orthogonal-basis-panels)
for the Boost revision, mode numbers, degree schedule, tolerances
and reference adapters. Results below are from the Intel launch
machine.

## Accuracy

Each family has 8,216 input points, four output modes and four
native widths. All 525,824 native fields are within the preset
absolute and relative budget against the 113-bit reference. The
widths agree exactly as binary64 values. The absolute errors span
a large range because individual polynomial values can have
hundreds of digits before the decimal point. The scaled column
uses the larger magnitude of the reference and the preceding
degree, or one when both vanish.

| Component | Largest absolute difference | Largest scaled difference | Fields outside budget in Boost default pass |
|---|---:|---:|---:|
| [Legendre](../../tests/test_associated_legendre.mojo) | 3.62·10²⁰² | 2.19·10⁻¹⁴ | 236 |
| [Laguerre](../../tests/test_laguerre.mojo) | 0.3212890625 | 1.30·10⁻¹³ | 0 |
| [Hermite](../../tests/test_hermite.mojo) | 4.12·10¹⁹⁷ | 1.68·10⁻¹⁴ | 0 |
| [Gegenbauer](../../tests/test_gegenbauer.mojo) | 0.001953125 | 2.19·10⁻¹⁴ | 0 |

Maxima in scientific notation are rounded up. The last column
compares one default reference field per input and mode to the
higher-precision reference, counting each discrepancy just once.
The fractional Laguerre adapter uses a wider Hermite intermediate
in both reference passes.

### Signed orders near one

For `n=m=1` and x = 1−2⁻³⁴, the direct identity gives
−1.0789593218631863·10⁻⁵. Default Boost returns
−1.0789593218788873·10⁻⁵. Its
[power calculation](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/legendre.hpp#L351)
uses 1−x², where rounding x² loses part of the small difference.
At larger orders this power can underflow before scaling. For
n = 127, m = 63 and x = 0.9999999999995453 the default pass
gave zero and the higher-precision result was
−2.101608178109785·10⁻²²³.

For each of the 236 discrepant fields, including 48 rounded to
zero, set h = abs(m) and use the exact factorials in the sum

`Σ (−1)^k (2n−2k)! x^(n−2k−h) / (k! (n−k)! (n−2k−h)!)`

for 0 ≤ k ≤ ⌊(n−h)/2⌋. Multiply by ((1−x)(1+x))^(h/2)/2ⁿ and
by (−1)ʰ for positive order or (n−h)!/(n+h)! for negative order.
Evaluate at n and the valid predecessor with 256 decimal digits.
Rounding the expansion to binary64 reproduced both reference
values for every point. The largest scaled difference for Kiln
on this subset was 5.78·10⁻¹⁵.

### Regression tests

The first ordinary recurrence at degree 192 and λ = −1/4 missed
the budget for x = ±(1−2⁻⁵³). All widths gave approximately
−0.000106241191294396. The reference gives
−0.00010624119129470306. Propagating the deviation from the
endpoint ratio corrected both cases. Applying that method to
Laguerre at n = 4,096 and x = 10⁻¹³ also exposed loss of repeated
small additions. The final implementation carries their residual.
The tests retain both cases with the original panel tolerance
unchanged.

The tests also exercise minimum subnormal arguments, the largest
finite input, signed orders at both endpoints, zero and excessive
derivative orders, invalid plan coefficients, nonfinite shapes
and the first error in a batch. For a custom family, a Chebyshev
plan agrees with cos(nθ) at x = cos(θ). Two other policies check
construction errors and an intermediate magnitude beyond binary64.

| Family | Independent checks |
|---|---|
| Legendre | Differentiated Rodrigues coefficients and Gauss–Legendre products at fixed order, scaled by the factorial ratio |
| Laguerre | Generalized binomial sum, first derivatives, endpoint products and exp–sinh integration with weight x exp(−x) |
| Hermite | Coefficients from both generating functions and Gauss–Hermite products with weight exp(−x²) |
| Gegenbauer | Legendre at λ = 1/2, sin((n+1)θ)/sin(θ) at λ = 1 and Gauss–Legendre products with weight 1−x² at λ = 3/2 |

## Timing procedure

Use the Intel Core Ultra 7 255H, AVX2, powersave, pinned to P core 3,
Mojo 1.3.0 (421b1046) and G++ 16.2.1 with the
[inference flags](../references.md#inference-panels). Prepare the
[deterministic inputs](../../benchmarks/orthogonal_inputs.mojo)
outside the timer. No random seed is needed. Use the first 7,
67 and 1,027 arguments in groups 0, 2, 4, 6 and 7 (degrees 0, 7,
31, 127 and 192). Retain the comparison mode numbers. Skip mode
3 for Laguerre in timings because the Hermite identity has a
different cost. Use [Legendre](../../benchmarks/associated_legendre.mojo),
[Laguerre](../../benchmarks/laguerre.mojo), [Hermite](../../benchmarks/hermite.mojo)
and [Gegenbauer](../../benchmarks/gegenbauer.mojo) with the
[batch timer](../../benchmarks/gamma_timing.mojo).

Each call includes a fresh output of k binary64 values. Native
allocates a zero-filled list. C++ reserves k slots then appends
one answer per argument. Keep the input opaque and the output
observable. At the first, middle and last positions sum
abs(y)+y/4 and consume the accumulated score. Check the score
against the corresponding high-precision rows to within
4·10⁻¹²(1+abs(expected)). Use max(2,⌊1024/k⌋) calls per sample,
two warmup samples and seven retained samples. Rotate the first
native width. Warm the host with an extra native process, then
run three rounds. In round two run Boost first. In the other
rounds run Mojo first. Report the median of the three process
medians in ns per complete batch.

For paired measurements use widths 2, 4 and 8. Build the baseline
and candidates into the same process, alternating the first width
and rotating the first version with each sample and width. Repeat
three times and compare process medians within each run. The
baseline processes one group at a time with the same endpoint
compensation. The first experiment interleaves two groups, four
groups or four groups with a single wide endpoint correction.
The second compares a cap of 16 lanes with the same cap plus a
single-group shortcut when k ≤ w. Interleave four groups at width
2 or 4 and two at width 8. In paired files encode version v as
100v+w with v = 0 for the baseline, increasing in the order above.

## Intel results

All 23,625 timed scores and 99,225 paired scores met the prescribed
tolerance. The largest error divided by 1+abs(expected) was below
1.10·10⁻¹³. The table shows selected medians in ns at native widths
1, 2, 4 and 8, with Boost double as the comparison. The W4 range
covers the three process medians. The last column gives the range
of paired ratios at width four for the selected interleaving policy.
Divide baseline time by candidate time, so values above one favor
interleaving.

| ID | k | Degree | Mode | W1 | W2 | W4 | W8 | Boost | W4 range | W4 paired |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| E081 | 7 | 192 | 0 | 8,051.7 | 1,412.5 | 1,626.7 | 1,402.6 | 8,214.4 | 1,620.7–1,657.8 | 1.523–1.561 |
| E081 | 67 | 31 | 0 | 9,130.2 | 2,398.7 | 2,105.5 | 2,211.1 | 7,266.1 | 2,100.8–2,110.5 | 1.482–1.490 |
| E081 | 1,027 | 0 | 0 | 9,567 | 2,356 | 2,092.5 | 2,084 | 1,387.5 | 2,077.5–2,128 | 1.705–1.757 |
| E081 | 1,027 | 192 | 0 | 1,246,959 | 223,560 | 162,328 | 169,856.5 | 1,217,297.5 | 162,196.5–163,245.5 | 2.241–2.249 |
| E081 | 1,027 | 192 | 3 | 963,743 | 373,466.5 | 341,576.5 | 344,859.5 | 753,260.5 | 341,560–343,923.5 | 1.330–1.334 |
| E082 | 7 | 192 | 0 | 8,447 | 1,403.2 | 1,618 | 1,396.7 | 16,884.8 | 725.3–1,690.7 | 1.611–1.656 |
| E082 | 67 | 31 | 0 | 9,832.8 | 2,103.6 | 1,536.5 | 1,544.1 | 24,183.6 | 696.8–1,536.9 | 2.022–2.025 |
| E082 | 1,027 | 0 | 0 | 7,869.5 | 2,104.5 | 1,620.5 | 1,638 | 3,924.5 | 740.5–1,632 | 1.746–1.808 |
| E082 | 1,027 | 192 | 0 | 1,260,152.5 | 194,344 | 124,601.5 | 128,280 | 2,466,965 | 124,591.5–124,795 | 2.636–2.776 |
| E082 | 1,027 | 192 | 2 | 1,248,156.5 | 191,922.5 | 123,130.5 | 126,387.5 | 1,291,636.5 | 123,050.5–123,744.5 | 2.769–2.786 |
| E083 | 7 | 192 | 0 | 1,097.5 | 247.8 | 264.7 | 247.2 | 1,361.5 | 264–266.2 | 1.383–1.407 |
| E083 | 67 | 31 | 0 | 1,146.2 | 291.5 | 227.2 | 227.1 | 1,097 | 226.5–227.7 | 1.778–1.790 |
| E083 | 1,027 | 0 | 0 | 5,690.5 | 663 | 535.5 | 528.5 | 674.5 | 529–574.5 | 1.726–1.859 |
| E083 | 1,027 | 192 | 0 | 161,607.5 | 23,660 | 13,862 | 13,838 | 199,081 | 13,830–13,868.5 | 2.826–3.057 |
| E083 | 1,027 | 192 | 1 | 153,234 | 23,223 | 14,669.5 | 14,620.5 | 203,270 | 14,664.5–14,733.5 | 2.822–3.059 |
| E084 | 7 | 192 | 0 | 8,164.1 | 1,393.7 | 1,684.9 | 1,388.1 | 3,240.1 | 1,615–1,840.3 | 1.533–1.547 |
| E084 | 67 | 31 | 0 | 9,315.6 | 2,435.7 | 2,059.3 | 2,158.3 | 3,397.9 | 2,055.1–2,060.3 | 1.573–1.582 |
| E084 | 1,027 | 0 | 0 | 8,186.5 | 2,203.5 | 1,892 | 1,840 | 1,371.5 | 1,886.5–1,953 | 1.771–1.788 |
| E084 | 1,027 | 192 | 0 | 1,244,338 | 223,663 | 161,134 | 168,726 | 472,391.5 | 161,109–161,312 | 2.276–2.294 |
| E084 | 1,027 | 192 | 3 | 1,230,212 | 221,000.5 | 159,330 | 166,913.5 | 477,359.5 | 159,284.5–159,430 | 2.284–2.285 |

Interleaving independent arguments hides part of the latency of
each degree step. In the first experiment, for k = 1,027, degree
192 and mode 0, four groups at width four gave ratios from 2.24
to 2.80 for the three families with endpoint compensation. A
single wider endpoint correction gave ratios from 1.04 to 2.04.
At width eight with those same inputs, two groups gave ratios
from 1.36 to 1.55 and four groups from 1.13 to 1.36. The Hermite
recurrence has no endpoint correction. It also favored two groups
at width eight, with ratios above 1.70 compared with 1.19–1.28
for the four-group variants.

Keep the 16-lane cap and handle k ≤ w as one group. For Legendre
at width eight with k = 7, degree 192 and mode 0, the paired range
changed from 0.824–0.870 to 1.001–1.003 with this shortcut. Higher
order Legendre still spends work building the initial power.
For constant polynomials Boost took less time in several rows.
The variation across short Laguerre runs also makes small timing
differences inconclusive. The default width stays one.

GNU `size` reported text sizes of 69,141, 66,289, 60,497 and
67,261 bytes in ID order for the complete native drivers, including
four widths, input generation and measurement.

## Verification

Twelve focused Intel runners passed all 89 cases including 25
new cases. Twelve examples agreed between source and the compiled
package. Eleven unsupported specializations were rejected. The
E077–E080 comparison replay reproduced 115,024 fields after
sharing the block loop. Generic x86-64 execution passed 60 cases
across eight runners. Generic AArch64, Cortex-A78 and Zen 5 objects
are compile checks. Execution on blue1 remains pending.

The clean Intel run left all 1,196 formatted files unchanged.
The package occupied 4,774,486 bytes. All 348 test tasks passed,
covering 1,796 cases in 345 summaries with no skips and three
standalone assertion programs. All 346 examples ran. The existing
unused loop variable warning in the linked deque test remains.
The source manifest matched before and after the run.
