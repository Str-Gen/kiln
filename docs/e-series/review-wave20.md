# E077–E080 · Real special functions

The [API guide](../transcendentals.md) covers branch conventions,
complexity, series and continued fractions. The [comparison procedure](../references.md#real-special-function-panels)
pins the Boost files and acceptance budgets. These are Intel results.

## Accuracy

Each group contains 1,027 arguments or pairs. Compare 7,189 rows
from each reference with 28,756 native rows per ID, retaining all
four widths including one. Require identical keys and input values.
The 115,024 native rows passed the higher-precision comparison, which
keeps the direct radian ratio at Boost double precision.

| Component | Fields outside budget against default double across widths | Checks on the matched reference |
|---|---:|---|
| Lambert W | 18,812 | Maximum relative errors 4.61·10⁻¹⁶ for W₀ and 2.73·10⁻¹⁶ for W₋₁ |
| Ei and Eₘ | 2,468 | All five results per point passed, including the zero of Ei |
| Real zeta | 0 | Maximum relative error 2.70·10⁻¹³ for both policies |
| Sine ratios | 20 | Maximum absolute error times 1+abs(x) was 9.06·10⁻¹⁶ |

All widths gave the same results for the first three IDs. For E080
the maximum scaled difference from width one was 8.28·10⁻²⁵ or less.
These are empirical maxima on the stated inputs.

### Reference differences

**Lambert W.** The 14,704 near-join discrepancies include
x = −0.36787944117144156. W₀ from Boost double was
−0.9999999350473456. Kiln and the rounded 113-bit evaluation gave
−0.9999999355214081. The other 4,108 fields were rejected subnormal
inputs on W₋₁. For example, at −2.6534594093064·10⁻³¹⁰ the finite
result was −719.4039376067306.

Independently check both branches by evaluating the defining map
at 90 decimal digits. Check its direction on the requested side of
−1 and begin with midpoints to the two neighboring binary64 values
of each returned root. Enlarge to whole adjacent steps as necessary.
All 14,378 scalar brackets enclosed the input within four steps.
Forming z with (1+√(1+ex))² in the denominator initially required
six. Expanding that square reduced the worst displacement.

**E₁.** In group 4 Boost double gave zero for 651 positive
representable answers. Of those, 617 fell outside the two-subnormal
allowance at each width. For example, at 711.3671875 the result
is about 1.6012266439·10⁻³¹². For each of the 1,027 arguments y
factor exp(−y)/y out of the integral and integrate the first 20
geometric terms of 1/(1+v/y) against exp(−v) for v ≥ 0. The terms
multiply by −k/y. The next positive term bounds the remainder.
At 90 decimal digits both ends rounded to the same binary64 number,
matching the 113-bit replay in every case. Kiln matched that rounding
878 times and differed by at most five representable steps.

**Normalized derivative.** The first C++ adapter divided a small
difference of two Boost functions by x. At x = 0.001220703125 this
gave −0.004015946405343129. The independent small-argument series
and Kiln give about −0.0040159464054408. Five inputs, counted over
four widths, exceeded the budget. Extending the derivative series
to 1/64 in the adapter passed all cases with the original budget.
Retain the first replay as well as the corrected one.

### Stress checks

For Eₘ take orders 1, 2, 3, 7, 8, 15, 20, 30, 31, 32, 33, 34, 37,
48, 64, 96, 127, 255, 1,000, 65,535 and 4,294,967,295 at widths
one and eight. Use the following 666 positive arguments.

- 5·10⁻³²⁴, 10⁻³¹⁰, 10⁻²⁸⁰, 10⁻⁵⁰, 10⁻¹⁹, 10⁻¹⁸, 10⁻¹⁶,
  10⁻⁸, 10⁻⁵, 1/8 and 1/2.
- Powers of two from exponent −1022 to −1 in steps of 17.
- (2i+1)/128, i+3/4 and 4i+1/8 for i = 0…192.
- 1, 2, 40, 708 and 737 and their immediate binary64 neighbors.

Use 90 decimal digits. For x ≤ 2 use the logarithmic E₁ series
and recurrence through order 255. For larger orders start 50
recurrences earlier from zero. The initial error is at most 1,
and each multiplier has magnitude at most 2/(m−50).
For x > 2 use a backward fraction with depth K = 512 below 4,
200 below 25 or 70 otherwise. Enclose the last denominator between
x+m+2K−(K+1) and x+m+2K. Both bounds propagate monotonically
backwards. Require the final gap below 10⁻³⁰ relative. All 27,972
values passed. The largest relative error among normal results was
1.34·10⁻¹⁵.

For zeta use both halves of each interval [−k−2,−k] for even
k = 260…298. Bisect in binary64 bit order between each even zero
and the odd midpoint to locate the transition to overflow. Check
the finite edge and ten neighboring values in each direction.
Use a 90-digit independent reflection calculation with a 45-term
reduced sine, ten Stirling corrections and ζ(1−s) rounded to 1.
After removing duplicates all 504 signs and overflow decisions
matched. The largest finite relative error was 2.61·10⁻¹³.

The shared kernels passed the existing E055 and E056 interpolation
panels, each with 38,872 rows. All 1,024 [E016 orientation fields](slerp.md)
agreed with Boost.QVM within 3.34·10⁻¹⁶ absolute. The changed E075 and
E076 paths passed 24,648 and 28,756 rows respectively under the
[existing probability criteria](review-wave19.md#accuracy).

## Intel timings

Use a single P core (3) on the Intel Core Ultra 7 255H, AVX2,
powersave, Mojo 1.3.0 (421b1046) and G++ 16.2.1. Use the
[recorded flags](../references.md#inference-panels). Prepare the
first n rows of each deterministic group before timing, n = 7, 67,
1,027. The [timer](../../benchmarks/gamma_timing.mojo) averages
max(2,⌊1024/n⌋) calls per sample. Rotate the first width, discard
two warmup samples and retain seven. Use an extra native process
to warm up, then three separate rounds, starting with Boost in the
second. Report the median of the three process medians in ns per
complete batch.

Include allocation, evaluation and disposal of one 8n-byte output
array. Kiln initializes the list and overwrites it by group. The
C++ adapter reserves n slots and appends the successive scalar
results. Hold the input and output at compiler barriers. Sum
abs(y)+y/4 at the first, middle and last positions. Require the
repeated checksum to differ from its reference by less than
4·10⁻¹²(1+abs(reference)). All 18,585 timings passed, with a
maximum scaled checksum error below 9.89·10⁻¹⁴.

- [Lambert W](../../benchmarks/lambert_w.mojo) uses groups 0, 3 and
  6, both branches. Keep groups containing the problematic near-join
  and subnormal arguments out of timing.
- [Exponential integrals](../../benchmarks/exponential_integral.mojo)
  use 0, 1, 2, 3 and 6 for Ei and Eₘ at m = 0, 1, 3 and 37.
- [Zeta](../../benchmarks/riemann_zeta.mojo) uses all groups with
  the default compensated policy.
- [Cardinal sine](../../benchmarks/cardinal_sine.mojo) uses all
  groups and all three operations. Compare the derivative with the
  corrected adapter. Its timing includes the composed evaluation.

| n = 1,027 | j | w = 1 | 2 | 4 | 8 | Boost |
|---|---:|---:|---:|---:|---:|---:|
| W₀, negative | 0 | 8,454.5 | 5,735.5 | 3,796.0 | 4,082.5 | 3,459.0 |
| W₋₁, negative | 0 | 65,964.0 | 47,889.0 | 26,686.0 | 17,452.0 | 18,112.0 |
| W₀, large | 3 | 60,548.5 | 53,532.5 | 25,401.0 | 15,931.5 | 8,071.0 |
| W₋₁, small abs(x) | 3 | 74,342.0 | 46,833.0 | 25,802.5 | 16,182.0 | 28,632.0 |
| W₀, central | 6 | 8,960.5 | 5,375.0 | 3,377.5 | 3,654.5 | 3,025.0 |
| Ei, small positive | 0 | 19,922.0 | 6,459.5 | 4,331.5 | 3,926.0 | 6,076.0 |
| E₁, small | 0 | 6,775.0 | 5,688.0 | 3,535.0 | 2,952.0 | 4,924.5 |
| E₃, small | 0 | 10,358.5 | 7,676.5 | 5,160.5 | 4,477.0 | 614,228.5 |
| E₁, 1…13 | 1 | 40,081.5 | 21,267.5 | 11,524.5 | 8,941.0 | 5,948.5 |
| E₃₇, 1…13 | 1 | 9,974.5 | 5,815.0 | 3,400.5 | 3,132.5 | 113,923.5 |
| Ei, negative | 2 | 39,908.5 | 22,104.0 | 12,323.0 | 10,167.5 | 6,315.5 |
| Ei, mixed | 6 | 19,283.5 | 20,738.0 | 18,816.0 | 19,377.5 | 5,305.0 |
| Zeta, s > 1 | 0 | 82,722.5 | 48,276.5 | 25,926.0 | 16,721.0 | 6,985.5 |
| Zeta, near 1 | 2 | 4,306.0 | 2,240.5 | 1,523.0 | 1,418.0 | 3,386.0 |
| Zeta, reflected | 3 | 47,379.5 | 35,937.0 | 25,399.5 | 24,667.0 | 29,212.5 |
| Zeta, mixed | 6 | 50,541.5 | 53,292.5 | 35,543.5 | 27,075.0 | 11,723.5 |
| Sinc, central | 0 | 4,224.5 | 1,871.5 | 565.0 | 566.0 | 3,564.0 |
| Derivative, central | 0 | 6,308.5 | 2,480.0 | 602.5 | 614.0 | 4,935.0 |
| Radian, central | 0 | 4,012.0 | 3,360.0 | 608.5 | 581.5 | 3,163.5 |
| Sinc, tiny | 3 | 4,222.0 | 1,861.5 | 552.0 | 564.5 | 2,863.0 |
| Sinc, mixed | 6 | 5,179.5 | 3,081.5 | 1,713.5 | 1,744.0 | 3,736.0 |
| Derivative, mixed | 6 | 6,901.5 | 4,438.0 | 2,382.0 | 2,368.0 | 6,661.0 |
| Radian, mixed | 6 | 21,061.5 | 21,173.5 | 20,721.5 | 20,010.5 | 19,826.0 |

Across the 295 configurations at this length the median relative
range of process medians was 0.39% and the maximum was 15.66%.
Divide the range by the median. Within each process the median
absolute deviation divided by its sample median had a median of
0.18% and a maximum of 13.02%.

The mixed Ei group runs several formulas within a group. At width
eight it took slightly longer than width one. The long positive
zeta prefix improves with width here, but Boost double was faster
for group 0. For the central sine ratio the best two native widths
were close. Use the actual distribution when selecting a width.

### Paired changes

Repeat at n = 67 and 1,027, widths 1, 4 and 8. Compare two paths
in one executable. Alternate which runs first by sample and turn,
rotating the width order as above. Retain the same two warmups,
seven samples, checksums and three processes. The table gives ranges
over processes of the old median divided by the revised median at
1,027 inputs. Higher than one favors the revision. Keep all raw
results together with the rejected paths under `profiling/E0NN/intel/`.

- **W.** Start the principal middle region at log1p(x) and use four
  direct Halley steps for the baseline. The revision uses the mapped
  series. The log-domain paths take three steps instead of four,
  changing the lower seed adjustment from 1/2 to 7/16.
- **Exponential integrals.** The baseline sums successive positive
  fraction increments with compensation until all increments are at
  most 10⁻¹⁹ times the sum or 256 steps. The revision evaluates
  precomputed numerator and denominator polynomials. Also shorten
  the 116-term ordinary Ei series to 20 for groups through one.
- **Zeta.** Pair the eight prefix powers before the accumulator and
  short-circuit groups entirely near the pole. The baseline fed
  eight separate terms and always evaluated the general expansion.
- **Sine.** The baseline always reduces the normalized argument and
  evaluates both series. Skip reduction for central vector groups
  and use the tiny-argument limits for scalar and radian inputs.

| ID, operation | j | w = 1 | w = 4 | w = 8 |
|---|---:|---:|---:|---:|
| E077 W₀ | 6 | 6.134–6.144 | 8.846–8.872 | 4.211–4.226 |
| E077 W₋₁ | 3 | 1.280–1.281 | 1.269–1.270 | 1.232–1.233 |
| E078 Ei | 0 | 0.932–0.937 | 2.058–2.059 | 1.662–1.680 |
| E078 E₁ | 1 | 3.003–3.009 | 5.063–5.323 | 4.171–4.259 |
| E078 E₃₇ | 1 | 7.692–7.703 | 7.109–7.150 | 4.842–4.871 |
| E079 zeta | 0 | 1.078–1.082 | 1.146–1.147 | 1.249–1.316 |
| E079 near pole | 2 | 19.648–19.874 | 18.321–19.199 | 14.519–14.671 |
| E080 sinc | 0 | 0.848–0.852 | 2.661–2.684 | 2.711–2.714 |
| E080 derivative | 0 | 0.895–0.899 | 3.582–3.632 | 3.530–3.558 |
| E080 radian | 0 | 1.005–1.007 | 0.918–0.951 | 0.876–0.883 |
| E080 derivative | 3 | 4.160–4.173 | 26.890–27.094 | 26.361–26.404 |

All 14,868 paired timings passed the consumed-result check. Keep the
central path despite its scalar regression here because of the vector
and mixed gains. For radian inputs the extra test slows ordinary
central data at width eight, but the tiny group took 9.50–9.72 times
as long on the previous path.

Use the same paired method for the [wave 19 groups](review-wave19.md#intel-timings).
All 8,568 observations passed, including a rejected change to gamma
shape preparation. Passing an extra argument to specialize the forward
evaluation cost about 10% at width one on gamma group 1. Retain the
existing gamma path. Replacing the three central inverse-erf Halley
steps by the series gave ratios 18.26–18.38 for group 0 at width
eight. For group 2 the width-one ratio was 0.458–0.460 and the
width-eight ratio was 4.46–4.50. Owen's T with the tiny-slope limit
gave 24.00–25.81 for group 4 at width eight. On group 2 its ratio
was 0.906–0.993. The [probability guide](../probability-kernels.md#normal-integrals)
gives the series and error arguments.

## Review of waves 17–20

Keep one indexed error type for real special functions, with separate
domain, pole and range cases. The public calls name branches and
complements explicitly. Forward and inverse probabilities share shape
preparation. Keep the uniform one-span traversal, four-chain evaluator,
half-cell reduction and bounded exponent scaling private. E075 and
E080 both need a central polynomial. The latter also shares behavior
with earlier interpolation and quaternion code. The policy on E079
remains useful for evaluating the cost of compensation.

The order of Eₘ changes the table and whether a recurrence is needed,
so it is a compile-time parameter. The resulting E078 benchmark has
149,629 bytes of text by GNU `size`, including the driver and five
operations at four widths. The corresponding E077, E079 and E080
sizes were 81,245, 77,385 and 69,015 bytes. A caller requiring
arbitrary runtime orders would need a separate bounded algorithm.
Avoid dispatching over all possible orders.

For package compile cost, use the clean wave 16 sources and the wave 20
candidate with their verified manifests. Run `pixi run --offline --locked
mojo precompile src/datastructures -o <output>` on the same Intel host.
Write a fresh output each time. Warm both trees once, then run three
alternating rounds beginning with wave 20, wave 16 and wave 20.
Include Pixi startup. No competing verification was running on that host.

| Wave | Wall seconds | Median | Package bytes in isolated full run |
|---|---|---:|---:|
| 16 | 14.193, 14.216, 13.943 | 14.193 | 4,464,292 |
| 20 | 15.256, 15.265, 15.282 | 15.265 | 4,726,533 |

Compare package sizes only within the same build procedure. The
separate timed outputs were 4,462,578 and 4,726,732 bytes. The
full-run package grew by 262,241 bytes, about 5.9%. Compile time
is a local observation.

## Verification

On Intel, 24 new cases and 79 related cases passed in 17 runners.
The 17 corresponding examples had identical output from source
and the built package. Eleven invalid specializations were rejected.
Generic x86-64 execution passed 47 cases in eight runners. Generic
AArch64, Cortex-A78 and Zen 5 objects compiled. Execution on the
assigned blue1 host remains pending.

The isolated, locked Intel run left all 1,177 files unchanged during
formatting and built a 4,726,533-byte package. All 344 test tasks
passed, with 1,771 cases across 341 summaries, no skipped cases and
three standalone tasks. All 342 examples ran successfully. The source,
benchmark, test, example and manifest hashes matched after the run.
