# E037–E040 · Solving real equations

Use [TOMS 748 and safeguarded derivative methods](../root-finding.md)
for one root of a callback on an interval. These two APIs share a sign
bracket, a stopping rule, an evaluation budget and typed failures.
[All real cubic and quartic roots](../real-roots.md) use a different
contract. They take the exact binary64 coefficients, count multiplicities
and locate each rank before rounding. Tangencies need no sign change.
Both degrees share a single implementation.

## Correctness

The [reference procedure](../references.md#real-root-solver-panels)
defines the input formulas, tolerances, exact Boost.Math revision,
compiler setup and timing checks. This report covers the Intel run.

| Operation | Cases per variant | Matching Boost estimates | Maximum absolute difference |
|---|---:|---:|---:|
| TOMS 748, widths 1, 2 and 4 | 384 | 384 | 2.55 × 10⁻¹² |
| Safeguarded Newton | 384 | 372 | 4.45 × 10⁻¹⁶ |
| Safeguarded Halley | 384 | 372 | 4.45 × 10⁻¹⁶ |
| Cubic, widths 1, 2 and 4 | 384 | 896 roots | 2.23 × 10⁻¹⁶ |
| Quartic, widths 1, 2 and 4 | 512 | 1,280 roots | 2.23 × 10⁻¹⁶ |

Both Boost derivative methods threw evaluation errors on indices
116–127 for (x−t)(1+x²). These twelve calls per method have no paired
estimate. All native calls converged and the analytic check against t
passed, including a [regression test](../../tests/test_safeguarded_newton.mojo)
on those inputs. The largest paired absolute residuals were 1.21 × 10⁻¹⁰
for TOMS 748 and 1.78 × 10⁻¹⁵ for the derivative methods. The polynomial
panels agreed on every count. The maximum normalized residual across both
implementations was below 2.75 × 10⁻¹⁶. All native variants of the same
algorithm agreed exactly.

A separate native audit compared 100,000 filtered signs with direct
dyadic evaluation, with no disagreements. It used 250 degree-four
polynomials, all members of each Sturm sequence and 80 points including
signed zero, ±1, extreme normals and subnormals. The UInt64 generator
started at 82469031, multiplied by 6364136223846793005 and added
1442695040888963407 modulo 2⁶⁴. For every seventh polynomial draw five
integers modulo 63 minus 31. Otherwise take a word w per coefficient.
When w is divisible by 8, use ((w mod 63)−31)/8. Otherwise retain its
sign and fraction and set the exponent field to (w >> 8) mod 2047.
After the eight fixed points draw 72 points the same way, then proceed
to the next polynomial. The longest observed exact magnitude had 245
64-bit words. This exercise targets the floating filter. The independent
factored, repeated, nearly coincident and scale tests cover the root
algorithm and its rounding decisions.

All 26 tests in the four affected runners passed in host and generic
Linux x86-64 builds. The examples printed identical output from source
and the package. A nonconforming callback sample, an invalid TOMS 748
width and an invalid isolation width all failed compilation as expected.
Generic Linux AArch64 code generation succeeded for each test, example
and benchmark. The four drivers also compiled for Cortex-A78. AMD and
native ARM verification remain pending.

## Measurement method

The Intel Core Ultra 7 255H run used Linux x86-64, logical P core 3 with
AVX2, the powersave governor and an exclusive Kiln timing lock. Run
`pixi run --offline --locked build` then use Mojo 1.3.0 (421b1046)
with `mojo build -O3 --fp-mode contract=off -I build` and host defaults.
Build the isolated Boost equivalents with G++ 16.2.1 using
`-std=c++17 -O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`. Pin
each process with `taskset -c 3`. Rotate the order across three runs
per program. Each process discards two warmups per configuration and
retains seven samples. Report the median of 21 samples with median
absolute deviation in parentheses. Times are ns per whole solve.
All 2,121 primary timing rows including exploratory variants passed
the checksum checks. Raw CSVs and traces are under the ignored
`profiling/E037/intel` through `profiling/E040/intel` directories.

Process rates varied, especially on the later polynomial families.
For example, the scalar mixed quartic process medians were 37.29, 16.80
and 37.39 µs. A small pooled median deviation can obscure this variation.
Treat the tables as observations for the recorded workloads. The Boost
columns have different output contracts for derivative and polynomial
methods, so the times alone cannot isolate implementation costs.

## Bracket measurements

The [TOMS 748 driver](../../benchmarks/toms748.mojo) solves from fresh
endpoints, with no heap scratch. The widths only group inverse cubic
weights. They leave the order of callbacks unchanged.

| Function | Width 1 | Width 2 | Width 4 | Boost |
|---|---:|---:|---:|---:|
| x²−t | 147.89 (0.14) | 123.92 (0.35) | 117.15 (0.47) | 86.13 (0.06) |
| (x−t)(1+x²) | 230.17 (0.13) | 200.28 (0.15) | 189.52 (0.33) | 164.79 (0.09) |
| x³−t | 213.10 (0.11) | 184.00 (0.14) | 176.05 (0.27) | 147.08 (0.20) |

Trying one adjacent interior number when interpolation rounds back to an
endpoint reduced the total evaluations over 384 calls from 5,574 to
4,362. Maximum calls per family changed from 35, 16 and 36 to 12, 16
and 16. The median counts remained 9, 13.5 and 12.

The [derivative driver](../../benchmarks/safeguarded_newton.mojo) uses
the same three families and no heap scratch. Each native call preserves
both endpoints and their cached samples. Boost uses midpoint starts and
a digit target. Dashes reflect the excluded family with reference errors.

| Function | Newton | Halley | Boost Newton | Boost Halley |
|---|---:|---:|---:|---:|
| x²−t | 59.81 (0.10) | 58.54 (0.04) | 19.23 (0.03) | 19.56 (0.03) |
| (x−t)(1+x²) | 99.52 (0.24) | 90.22 (0.22) | — | — |
| x³−t | 73.83 (0.05) | 67.79 (0.16) | 25.58 (0.02) | 23.40 (0.05) |

## Polynomial measurements

The [cubic](../../benchmarks/cubic_roots.mojo) and
[quartic](../../benchmarks/quartic_roots.mojo) drivers include coefficient
construction, sequence building, isolation, rounding and traversal of
each fresh result. Kiln allocates the list, exact coefficients and
intermediates. The Boost implementation uses closed-form steps and a
fixed array with NaN placeholders. It is substantially faster here.
Choose Kiln's all-roots contract when exact classification of the input
numbers and deterministic rounding matter. For a known crossing,
bracketed solving has much lower measured cost on these simple functions.

| Family | Width 1 | Width 2 | Width 4 | Boost |
|---|---:|---:|---:|---:|
| Cubic, factored | 10768 (320) | 10472 (403) | 8827 (366) | 77.34 (1.45) |
| Cubic, single power | 3118 (39) | 3650 (27) | 3985 (24) | 49.20 (0.53) |
| Cubic, mixed | 10300 (441) | 9878 (341) | 8160 (307) | 73.15 (0.52) |
| Quartic, factored | 18361 (178) | 15924 (198) | 13410 (136) | 214.38 (0.77) |
| Quartic, single power | 7559 (42) | 6310 (71) | 6661 (72) | 51.54 (0.72) |
| Quartic, mixed | 37202 (459) | 31858 (289) | 26155 (354) | 77.45 (0.25) |
| Quartic, empty | 740 (22) | 746 (17) | 762 (10) | 45.54 (0.36) |

The trial with outward rounding after each Horner operation and the
intermediate trial with separate coefficient error arrays produced the
same traces as the compact norm filter. A subsequent paired comparison
covered 882 timing rows and checked all checksum and count fields.
Replacing the unused tail lane's largest finite argument by zero avoids
a subnormal reciprocal. Four-lane factored cubics changed from
32.66 (0.13) to 8.51 (0.06) µs. The same change made little difference
on four-real-root quartics at comparable process rates. The one-root
cubic still favors scalar search. Keep width explicit and default to one.

## Integration

With Mojo 1.3.0 (421b1046) the isolated locked Intel snapshot left
993 files unchanged under formatting and built a 4,034,869-byte package.
All 304 test tasks passed. The 301 suite summaries cover 1,516 tests
without failures or skips. Three assertion-only tasks also completed.
All 302 example tasks passed. The source manifest matched before and
after the run. The two AArch64 configurations are compile checks.
AMD runtime verification remains open.
