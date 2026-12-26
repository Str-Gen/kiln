# E089–E092 · Bessel and Airy functions

See the [API guide](../wave-functions.md) for domains, errors,
branches, scaling and asymptotic bounds. The [comparison procedure](../references.md#wave-function-panels)
pins both Boost revisions, sampling and tolerances.

## Intel correctness

All 718,200 requested native fields met the preset budgets at
widths 1, 2, 4 and 8. The four widths agreed exactly. The scale
column divides the largest error at each point by that point's
envelope and reports the maximum, rounded up.

| Component | 113-bit reference fields | Native fields | Maximum error / scale | Default Boost outside budget |
|---|---:|---:|---:|---:|
| [J and Y](../../tests/test_cyl_bessel.mojo) | 31,806 | 127,224 | 2.29·10⁻¹⁴ | 0 |
| [I and K](../../tests/test_modified_bessel.mojo) | 63,612 | 254,448 | 7.76·10⁻¹⁴ | 3,328 |
| [Cylinder derivatives](../../tests/test_bessel_prime.mojo) | 63,612 | 254,448 | 4.28·10⁻¹⁴ | 1,604 |
| [Airy](../../tests/test_airy.mojo) | 20,520 | 82,080 | 1.08·10⁻¹³ | 6,152 |

Keep the default Boost panels as raw evidence. Some differences
arise in the binary64 adapter. For order 512 at 711.58203125,
multiplying K by exp(x) overflows in the multiplier although
the scaled value is about 4.0768·10⁷⁵. Others arise before
scaling. At x = 739.51171875 with the same order, double I
returns 1.9062·10²⁴⁵ and the wide calculation gives
1.0544·10²⁴⁵. Derivative cases also include orders next to an
integer or half-integer. For order −3.0000000000000004 at
0.1875, I′ is about 0.00220532217660735 in the wide panel
and 0.00220532215941106 with the default call.

All default Airy misses are in groups 5, 6 and 9. Near
−95,117,236.328125 the phase already exceeds 10¹¹ radians.
At that input the default Ai is about 0.00147201404 and the
wide value is about 0.00147214020. The native kernel retains
the low part of the argument. For still larger magnitudes all
8,144 components of the separate reduced-phase check met the
budget, within 2.29·10⁻¹⁶ of the envelope. This includes the
most negative finite Float64.

## Singular tails

The 22,050 direct checks cover 18,403 finite results and
3,647 expected overflows. A zero coefficient previously allowed
an unused overflowing slope to contaminate a finite result.
For instance J′₂(10⁻¹¹⁰) is about 2.5·10⁻¹¹¹ even though
Y′₂ overflows. Skipping the unused derivative closed 38 such
failures. The regression also exercises very small nonintegral
orders and extreme custom weights.

The original 1,911 transition checks found 115 incorrect
overflow verdicts in the first version. At order 1/2, Y′ is
finite at 1.7013604669920164·10⁻²⁰⁶ and overflows at the
preceding floating-point value. Two-word evaluation around
the singular boundary resolved all 115. The additional 11,362
checks also matched the 140-bit verdicts. The largest relative
error of any finite transition result was below 8·10⁻¹⁵.

Independent native tests use the power series, half-integral
closed forms, the two Wronskians, reflection, integer parity,
symmetric derivatives, the Airy ODE at the origin and the
Airy Wronskian. The [ordinary tests](../../tests/test_cyl_bessel.mojo)
also compare pinned stdlib values at orders zero and one.

## Timing procedure

Use the Intel Core Ultra 7 255H with AVX2, powersave, fixed to P
core 3. Use Mojo 1.3.0 (421b1046), `-O3 --fp-mode contract=off`,
G++ 16.2.1, C++17 and `-O3 -march=x86-64-v3 -ffp-contract=off
-DNDEBUG`. Check the C++ dependencies against the pinned roots.
Use the [wave inputs](../../benchmarks/wave_inputs.mojo) and
[shared timer](../../benchmarks/gamma_timing.mojo). The inputs
are deterministic. Use the first 7, 67 and 513 samples from
cylinder groups 0, 1, 2, 4, 7 and Airy groups 0, 1, 2, 3, 4.
Modes start at zero in the field order of the reference panel.
These groups have matching default double Boost results.

Exclude grid construction. Include order setup, all function
evaluations, result allocation, consumption and destruction.
Observe the entire result and sum abs(y) + y/4 for the first,
middle and final elements. Consume max(2, floor(1024/n)) calls
per sample. Require each checksum to agree with the 113-bit
model within 4·10⁻¹² times one plus the absolute reference.
Use two warmups and seven timed samples, rotating the first
width. After one native warm process, run three pairs of
processes with Boost first in the second round. Report the
median of the process medians in ns per complete batch.

A separate same-process trial rotates four variants. Start
with 20 small-argument steps and 30 asymptotic terms. Variant 1
uses half-integral closed forms, 14 small steps with one
shared reciprocal per term and omits unused forward J work.
Variant 2 also evaluates 20 asymptotic terms by pairing
adjacent factors in reverse order. Variant 3 additionally
unrolls these two fixed loops at compile time. All variants
met the full grid budgets. The trial predates the final
singular-boundary refinement, which lies outside the timed
domains.

## Intel results

All 22,050 separate-process checksums and 70,560 paired checksums
met the budget. The maximum absolute checksum error divided by
one plus the absolute reference was below 7.23·10⁻¹⁴. Selected
medians follow. The range spans the three width-four process
medians. Trial is the within-process baseline time divided by
variant 3 time at width four. A ratio above one favors variant 3.

| ID | Group | Mode | n | Width 1 | Width 2 | Width 4 | Width 8 | Boost | Width 4 range | Trial |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| E089 | 1 | 0 | 7 | 5,417.8 | 4,262.3 | 3,623.2 | 2,778.5 | 1,741.8 | 1,604.5–3,877.6 | 0.933–0.934 |
| E089 | 4 | 0 | 67 | 24,204.6 | 30,092.7 | 30,784.5 | 22,760.4 | 10,247.7 | 13,824.5–31,170.2 | 0.959–0.966 |
| E089 | 0 | 0 | 513 | 92,910 | 51,444 | 28,807.5 | 19,121.5 | 3,624 | 28,775–28,859 | 1.137–1.365 |
| E089 | 1 | 1 | 513 | 438,655.5 | 325,042.5 | 301,868.5 | 213,705 | 192,904.5 | 301,433.5–312,883 | 0.927–0.932 |
| E089 | 2 | 0 | 513 | 18,230 | 13,798 | 10,446.5 | 10,322.5 | 34,012.5 | 10,394.5–10,709.5 | 1.760–1.803 |
| E089 | 4 | 0 | 513 | 193,788.5 | 242,781.5 | 255,123 | 179,754.5 | 78,561.5 | 241,590–257,022.5 | 0.963–0.969 |
| E089 | 7 | 1 | 513 | 449,058.5 | 222,733 | 117,145.5 | 67,001.5 | 191,464 | 52,749–118,875 | 1.067–1.122 |
| E090 | 0 | 0 | 7 | 835.2 | 534.4 | 310.5 | 257.2 | 60.3 | 310–707 | 1.245–1.252 |
| E090 | 4 | 2 | 67 | 13,282.5 | 20,415.7 | 17,246.2 | 14,155.7 | 24,891.6 | 7,790.7–17,293 | 1.133–1.144 |
| E090 | 0 | 0 | 513 | 125,410.5 | 69,739 | 38,137 | 25,465 | 3,605.5 | 17,170.5–38,146.5 | 1.049–1.279 |
| E090 | 1 | 1 | 513 | 128,682.5 | 140,469 | 110,553 | 90,464.5 | 107,332.5 | 110,526.5–127,122.5 | 0.860–0.954 |
| E090 | 2 | 2 | 513 | 12,063 | 6,904 | 4,257 | 3,663 | 216,384 | 4,247–4,274 | 5.373–5.497 |
| E090 | 4 | 3 | 513 | 65,310 | 120,322.5 | 101,688.5 | 84,154.5 | 83,870 | 101,660.5–101,853.5 | 1.168–1.179 |
| E090 | 7 | 2 | 513 | 466,402.5 | 233,805 | 119,556 | 78,422 | 322,728 | 119,426–119,559.5 | 1.184–1.187 |
| E091 | 1 | 0 | 7 | 5,402.8 | 4,365.2 | 3,931.3 | 2,882.9 | 3,958.9 | 3,882.1–3,993.9 | 0.935–0.935 |
| E091 | 4 | 3 | 67 | 8,560.3 | 15,867.6 | 13,909.3 | 11,485.9 | 21,415.3 | 13,902.2–13,911 | 1.167–1.168 |
| E091 | 0 | 1 | 513 | 59,851.5 | 26,510.5 | 14,350 | 14,570 | 10,426.5 | 14,350–14,377 | 1.891–1.893 |
| E091 | 1 | 2 | 513 | 262,856 | 213,920 | 147,989.5 | 112,987 | 398,152.5 | 147,973–148,253 | 1.000–1.001 |
| E091 | 2 | 0 | 513 | 20,026 | 15,093.5 | 11,673.5 | 10,686.5 | 58,653.5 | 11,658.5–11,679.5 | 1.723–1.807 |
| E091 | 4 | 1 | 513 | 190,004.5 | 234,984.5 | 233,580.5 | 169,865.5 | 201,063.5 | 233,081–235,504 | 0.968–0.973 |
| E091 | 7 | 3 | 513 | 407,157 | 203,941.5 | 104,591 | 57,472 | 463,021 | 104,575–104,610 | 1.154–1.155 |
| E092 | 0 | 0 | 7 | 308.8 | 294.6 | 283.7 | 368.7 | 681.4 | 279.5–283.9 | 0.977–0.979 |
| E092 | 3 | 2 | 67 | 5,555.3 | 3,687.9 | 2,555.9 | 2,497.3 | 14,994.5 | 2,543.5–2,567.4 | 1.288–1.314 |
| E092 | 0 | 0 | 513 | 4,679.5 | 3,237 | 2,150 | 1,856 | 45,759 | 2,135.5–2,155.5 | 0.975–0.989 |
| E092 | 1 | 1 | 513 | 268,535 | 239,050.5 | 175,055.5 | 127,931 | 159,657 | 171,209–176,109 | 1.008–1.008 |
| E092 | 2 | 2 | 513 | 493,651 | 386,834.5 | 356,642.5 | 250,860.5 | 330,617 | 355,512.5–385,331 | 0.823–0.853 |
| E092 | 3 | 3 | 513 | 52,692 | 35,933.5 | 23,639.5 | 18,742 | 123,675.5 | 23,590.5–23,852.5 | 1.165–1.207 |
| E092 | 4 | 0 | 513 | 27,251.5 | 17,097.5 | 10,486 | 8,840.5 | 38,405 | 10,456.5–10,494.5 | 1.561–1.581 |
| E092 | 4 | 1 | 513 | 60,001 | 47,465.5 | 39,482 | 38,811 | 809,934.5 | 39,410–39,570 | 1.287–1.293 |

The chosen kernels use variant 3. The paired measurements show
gains for half-integral J, the order-zero Y derivative and the
positive Airy tails. For the middle-argument Y and K examples in
group 1, the baseline was quicker. Uniform groups with long
recurrences can gain substantially from SIMD. In a mixed group
all lanes can wait for one slow continued fraction, and the
width-one scaled K batch in group 4 beat the vector widths.
The order-zero case also shows the cost of the general real-order
method relative to Boost's specialized call. Several E089 process
medians varied by more than a factor of two, so the independent
timings do not support a stable cross-library speed ratio.

The benchmark executable text sizes in order were 123,913,
133,400, 198,305 and 222,661 bytes. Keep the raw files in
`profiling/E089/intel` through `profiling/E092/intel`.
Use `double.csv` and `quad.csv` for Boost, `mojo.csv` for
the native results, `release-{check,boost}-{1,2,3}.csv` for
the timings and `pair-final-{1,2,3}.csv` for the trials.
Here `check` identifies the native driver rebuilt against the
final package.
The tail and transition files live with E091 and the extreme
phase results with E092.

## Verification

The 14 focused Intel runners passed 93 cases. All 14 examples
gave identical output from the source and the compiled package.
Twelve unsupported widths and one nonconforming combination
policy failed compilation as expected. All four generic x86-64
runners passed their 23 cases. The package produced identical
grid traces to the selected source candidate. Cross compilation
covered generic AArch64, Cortex-A78 and Zen 5. Execution on blue1
remains pending.

The clean Intel suite left all 1,235 Mojo files unchanged under
formatting and built a 4,945,737-byte package. All 356 test tasks
passed, with 1,839 cases in 353 runner summaries and three
standalone assertion programs. No tests were skipped. All 354
examples ran. The existing unused loop variable warning in the
linked deque test remains. The source manifest matched before
and after verification.
