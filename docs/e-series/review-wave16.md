# E061–E064 · Inference

The [mean and sequence tests](../inference.md) use the existing
compensated reducer, order statistic, lag product, exact product
accumulator and normal tails. The public variance policy selects
a standard error and degrees of freedom at compile time. No test
mutates a sample or chooses a significance cutoff.

## Accuracy

The [raw comparison protocol](../references.md#inference-panels)
covers 14,336 Boost inputs and 57,344 native results on the Intel
launch machine. Scores and degrees use absolute difference divided
by 1+|reference|. Probability errors are absolute. The last column
compares grouping with width one. The limits were 3×10⁻¹² and
exact agreement on discrete results.

| Test | Results | Score | Probability | Degrees | Grouping |
|---|---:|---:|---:|---:|---:|
| Student | 20,480 | 3.12×10⁻¹⁵ | 1.74×10⁻¹⁴ | 7.34×10⁻¹⁶ | 0 |
| Known variance | 8,192 | 1.46×10⁻¹⁵ | 1.67×10⁻¹⁵ | — | 0 |
| Runs | 12,288 | 2.06×10⁻¹⁵ | 1.89×10⁻¹⁵ | — | 0 |
| Ljung–Box | 16,384 | 1.16×10⁻¹⁴ | 1.58×10⁻¹⁴ | exact | 4.44×10⁻¹⁵ |

**Z probabilities.** The pinned one-sample function divides its
second argument by √n. Supplying the population standard deviation
matches the desired score. Its internal normal distribution also
has location n−1. For two samples it uses location n+m−1. At n=5
and input index zero the one-sample score is 2.7950849718747373.
The raw Boost p is 1.082487079905885×10⁻¹¹ and the standard-normal
two-sided p is 0.005188607552315572. The raw p differed from the
standard reference beyond the limit in 990 one-group and 1,008
two-group cases. All raw p-values followed the shifted formula.
The table compares to the independent standard-normal Boost tail.
Both reference fields are retained.

**Ljung–Box tails.** In 132 of 4,096 cases, raw 1−CDF rounded to
zero while the Boost direct complement remained positive. Kiln's
width-one results were positive throughout that subset, down to
2.95×10⁻¹⁷². The maximum relative difference on those 132 cases was
1.17×10⁻¹². The ordinary probability column uses the direct reference.

**Other models.** The default suite includes all 9,837 words of
lengths two through eight over three threshold states. It checks
sign counts, transitions, tie filtering and degenerate nulls. The
Student checks include the Cauchy and two-degree laws, shifted
observations, a custom variance rule, invalid outputs and matched
differences that would overflow. Ljung–Box uses integer-scaled
pair products and an independent upward gamma recurrence. All four
operations cover offset spans and odd tails.

### Very small probabilities

The [long-double grid](../references.md#inference-panels) retained
the original absolute plus relative error limits. The largest error
as a fraction of its allowed bound was 0.0071 on 17,446 Student
cases, 0.186 on 5,041 normal cases and 0.0165 on 12,663 chi-square
cases. The first valid grid rejected 105 results. Direct exponentiation
could discard the subnormal contribution in a positive tail. Splitting
the exponent before the final product resolved every rejection.
The smallest power in the grid uses the literal 2⁻¹⁰⁷⁴ because the
pinned `ldexp` requires a representable normal scale factor.

### Exact contrasts

For [1e300, 1e−100, −1e300] with population variance 1e−200 and null
zero, normalizing by the sample radius erased the middle observation.
The original score was zero and the exact score is 1/√3. The regression
test requires both signs, a permutation and unequal groups. The
fallback in [the z tests](../inference.md#scaling-and-cost) computes
the numerator in product bins before dividing by either count.

For i from 0 to 8,191, use H = 2^(520+i mod 504), M = 2^(i mod 101−50)
and s = 2^((91i mod 1011)−505). For j from 0 through i mod 17 set
p = ((17i+73j) mod 127−63)s. Append [H,p,M,−H,−M] on the left and
[−H,H,−p] on the right. Use variances s² and 2s² with null
((5i mod 13)−6)s for the one-group test. Cancel H and M symbolically,
then check both scores using the integer sum of p/s. All four widths
agreed exactly. The largest scaled score or absolute probability error
over the 16,384 comparisons was 1.23×10⁻¹⁵.

## Timing protocol

Use the Intel Core Ultra 7 255H (AVX2) with the powersave governor
and one process at a time pinned to P core 3. Compile with Mojo 1.3.0
(421b1046), G++ 16.2.1, [pinned revisions and flags](../references.md#inference-panels).
Run a native warmup process and three measured rounds of each driver,
alternating which executable starts first. Take two warmup samples and
seven retained samples per configuration in each round. Rotate the first
native width. Separate setup from queries and consume |statistic| +
statistic/8 + probability. Require finite timings above zero, the exact
sample grid and checksum agreement within 10⁻⁹(1+|reference|). Processor
frequency may vary across processes. Save CSVs under `profiling/E061/intel/`
through `profiling/E064/intel/` and `profiling/E059/intel/`.

Use the [same generator](../../benchmarks/inference_inputs.mojo) as
the raw panel with n in [7,67,1027,16387] and input indices 1 and 14.
Use max(2,floor(4096/n)) calls per sample. Prebuild input lists and
time all work inside each operation, including temporary allocations.

- [Student](../../benchmarks/student_test.mojo) uses m = n throughout.
  Compare one mean, paired differences, Welch and pooled estimates.
  Both paired implementations allocate a difference vector. Each
  independent test computes both sample variances inside timing.
- [Known variances](../../benchmarks/mean_z_test.mojo) compares one and
  two means. Time the Boost means, the matched standard errors and
  the standard-normal complement directly. The shifted raw probability
  is excluded from timed comparisons.
- [Runs](../../benchmarks/runs_test.mojo) compares a zero threshold
  and a separately computed median on a private copy.
- [Ljung–Box](../../benchmarks/ljung_box.mojo) uses one lag, automatic
  lag choice and min(31,n−1) with two fitted degrees removed in the
  last case. Kiln stores n deviations and k+1 correlations. Boost
  accumulates into k+1 words from the source on each lag.

### Lag preparation

In a second native executable use the same workloads and alternate
the previous [autocorrelation](../sample-statistics.md#c31--lagged-autocorrelation)
from `950bd98` and the new implementation within each sample. Both
feed the same final statistic and tail function. Width one preserves
the original compensated path. At wider settings extrema, normalized
means and deviations now run in groups. The denominator uses the
same block product reducer as the lagged numerators.

### Whole-line grid lookup

Replayed the 1,920 [whole-line results](review-wave15.md) byte for
byte including counts, levels and stopping indicators. Compare the
previous table lookup, compile-time unrolled scalar loads and paired
SIMD gathers in one process. Use the same three integrands, input
index (17i) mod 128 for i = 0…63, widths 1, 2, 4 and 8. Rotate version
order and check the sum of |v|+v/8 against the retained estimates
exactly. Compare every field at all 128 indices before timing. A
complete group uses indices 2|j|2^(8−level) and the following word,
both bounded by the 3,074-word table. Partial groups still visit
only the live points.

## Intel measurements

All 13,272 inference and lag checksums and 756 grid checksums
passed. Each time is ns per call, the median of three process
medians ± the median of the three within-process median absolute
deviations. Ranges give the smallest and largest paired ratios of
medians from those same processes. Times include returning the
statistic and probability. Each table specifies a fixed generator
index. The two samples in a paired or independent comparison each
have length n.

### n = 7, input 1

| Test | One lane | Four | Eight | Boost |
|---|---:|---:|---:|---:|
| One t | 113.1 ± 0.1 | 156.6 ± 0.2 | 188.8 ± 0.1 | 165.6 ± 0.1 |
| Paired t | 155.7 ± 0.2 | 187.4 ± 2.7 | 218.0 ± 0.3 | 190.1 ± 0.1 |
| Welch | 175.2 ± 0.1 | 231.7 ± 0.2 | 318.7 ± 0.4 | 167.4 ± 0.2 |
| Pooled | 163.3 ± 0.2 | 219.7 ± 0.1 | 308.0 ± 0.1 | 164.6 ± 0.1 |
| One z | 56.7 ± 0.0 | 83.1 ± 0.0 | 103.8 ± 0.0 | 44.8 ± 0.0 |
| Two z | 92.3 ± 0.1 | 102.5 ± 0.1 | 148.4 ± 0.2 | 58.6 ± 0.0 |
| Runs at 0 | 41.8 ± 0.0 | 40.6 ± 0.0 | 42.1 ± 0.0 | 12.3 ± 0.0 |
| Median runs | 90.1 ± 0.1 | 90.0 ± 0.1 | 90.2 ± 0.0 | 30.1 ± 0.0 |
| Lag 1 | 108.0 ± 0.1 | 124.9 ± 0.3 | 146.2 ± 0.2 | 60.0 ± 0.1 |
| Auto lags | 76.3 ± 0.0 | 91.6 ± 0.4 | 114.8 ± 0.3 | 53.3 ± 0.0 |
| 6 lags, fit 2 | 118.7 ± 0.2 | 134.4 ± 0.5 | 157.7 ± 0.6 | 60.4 ± 0.1 |

### n = 16,387, input 14

| Test | One lane | Four | Eight | Boost |
|---|---:|---:|---:|---:|
| One t | 68,714.0 ± 61.5 | 12,579.5 ± 16.0 | 10,294.0 ± 98.5 | 48,441.5 ± 3.0 |
| Paired t | 77,009.0 ± 221.5 | 16,739.5 ± 149.5 | 14,513.0 ± 168.5 | 119,314.5 ± 616.0 |
| Welch | 137,350.5 ± 88.5 | 24,776.5 ± 64.5 | 20,210.0 ± 21.0 | 96,647.5 ± 8.5 |
| Pooled | 137,229.5 ± 86.0 | 24,801.5 ± 48.5 | 20,191.5 ± 12.5 | 96,633.5 ± 5.5 |
| One z | 49,872.0 ± 52.5 | 7,514.5 ± 11.0 | 5,890.0 ± 66.0 | 6,624.0 ± 6.5 |
| Two z | 99,785.0 ± 144.0 | 14,971.5 ± 19.0 | 11,308.5 ± 124.0 | 13,137.5 ± 5.5 |
| Runs at 0 | 17,542.0 ± 102.0 | 8,377.0 ± 131.5 | 6,035.5 ± 66.5 | 40,805.0 ± 377.5 |
| Median runs | 111,961.0 ± 2,352.0 | 100,930.5 ± 972.0 | 100,584.0 ± 1,617.5 | 105,635.0 ± 1,876.5 |
| Lag 1 | 82,991.0 ± 112.5 | 14,543.0 ± 213.5 | 12,480.5 ± 257.5 | 19,495.5 ± 13.0 |
| Auto lags | 203,836.5 ± 170.5 | 28,513.0 ± 187.0 | 25,732.0 ± 274.5 | 77,170.5 ± 3.5 |
| 31 lags, fit 2 | 485,760.0 ± 984.5 | 59,472.0 ± 509.5 | 56,092.0 ± 242.5 | 211,632.0 ± 19.0 |

### Lag update

Earlier time divided by current time for input 14 and n = 16,387.
Values above one favor the new preparation.

| Lags | One lane | Two | Four | Eight |
|---|---:|---:|---:|---:|
| Lag 1 | 1.00–1.00 | 2.74–2.82 | 4.77–5.17 | 5.83–5.94 |
| Auto lags | 1.00–1.00 | 1.93–1.95 | 3.06–3.14 | 3.35–3.38 |
| 31 lags, fit 2 | 1.00–1.00 | 1.43–1.45 | 2.02–2.03 | 2.06–2.09 |

### Grid update

The three within-process alternatives refer to E059. The final
column divides the original time by the gather time.

| Integrand | Lanes | Original | Unrolled | Gather | Ratio |
|---|---:|---:|---:|---:|---:|
| Gaussian | 2 | 42,595.6 ± 92.6 | 40,596.0 ± 80.4 | 41,223.8 ± 205.6 | 1.03–1.04 |
| Gaussian | 4 | 24,549.0 ± 412.2 | 23,475.5 ± 158.9 | 23,007.8 ± 31.8 | 1.05–1.07 |
| Gaussian | 8 | 34,981.8 ± 375.2 | 13,377.4 ± 88.5 | 13,439.0 ± 9.7 | 2.58–2.62 |
| Cauchy | 2 | 52,160.5 ± 398.7 | 48,320.8 ± 365.8 | 48,507.0 ± 252.2 | 1.07–1.08 |
| Cauchy | 4 | 31,481.6 ± 372.4 | 30,461.1 ± 358.0 | 29,669.7 ± 292.9 | 1.05–1.06 |
| Cauchy | 8 | 57,783.2 ± 866.4 | 16,625.7 ± 33.4 | 16,487.1 ± 64.8 | 3.48–3.50 |
| Squared Cauchy | 2 | 58,250.1 ± 319.0 | 54,303.5 ± 336.5 | 55,025.8 ± 221.4 | 1.05–1.06 |
| Squared Cauchy | 4 | 37,758.3 ± 91.2 | 36,508.4 ± 64.8 | 35,838.9 ± 69.5 | 1.05–1.06 |
| Squared Cauchy | 8 | 62,302.8 ± 401.9 | 19,209.7 ± 46.1 | 19,161.7 ± 21.0 | 3.23–3.28 |

On the short input the scalar Student and z tests took less time
than either wider setting. Width one stays the default. On the
long input eight lanes reduced the time spent centering the data.
Selecting the median still dominated the median runs test. At one
lag the new preparation accounted for most of the Ljung–Box gain.
At 31 lags more work remained in the unchanged product loop.
For E059 the gathers had the largest effect at eight lanes.
Unrolling and gathering were close there, and both retained the
same summation order. These comparisons apply to the stated Intel
workloads.

## Review of waves 13–16

The shape-preserving entry points return the existing cubic type.
The higher-order splines and centripetal curve share interval
lookup. Spectral interpolation uses a private transform, leaving the
public API focused on values, derivatives and integrals. Integration
and numerical differentiation now accept one vector call protocol.
The mean tests reuse one set of compensated sample summaries. Keep
the exact fallback for known-variance contrasts, including small
residuals below a normalized sample's dynamic range.

Use runtime sample counts, tail alternatives and lags. Specialize
widths and the variance policy, since they change the loop shape
and the arithmetic. The inference drivers instantiated all four
widths. GNU `size` reported 88,167, 62,005, 45,387 and 71,113 bytes
of text for the Intel E061 through E064 drivers respectively. The
precompiled package went from 4,171,383 bytes after wave 12 to
4,464,292 after wave 16, including 59,795 bytes since wave 15.
Keep the Student and chi-square tail routines private until the
general incomplete beta and gamma work covers their domains and
the existing stress panels pass on the shared implementation.

## Verification

The 22 new tests passed on Intel together with 104 related cases.
Twelve invalid types, widths or variance policies failed compilation.
The four new examples and seven related examples had identical
output when imported from the package or source. Generic x86-64
passed 94 cases. Cross-compilation covered generic AArch64,
Cortex-A78 and Zen 5. Native execution on blue1 remains pending.

A clean Intel worktree matched the source manifest before and after the
run. Formatting left 1,100 files unchanged. The package built to
4,464,292 bytes. All 328 test tasks passed, including 1,671 cases
in 325 summaries and three standalone assertion programs. All 326
examples ran. The existing unused loop variable warning in the
linked deque test remains.
