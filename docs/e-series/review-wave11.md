# E041–E044 · Fractions and series

Use [exact convergents](../continued-fractions.md#exact-rational-inputs)
when a rational must be reconstructed from partial quotients. The
[generalized evaluator](../continued-fractions.md#generalized-coefficients)
returns a floating estimate with the same status convention as
[adaptive sums](../series-summation.md). For an alternating series with
smoothly decreasing magnitudes, the [Cohen transform](../series-summation.md#cohen-acceleration)
uses a fixed count and precomputed weights.

## Correctness

The [input panels and tolerances](../references.md#fraction-and-series-panels)
define the comparison domain for the four Boost.Math headers. The
reported differences are maximum absolute errors on Intel. The last
column compares with a rational calculation rounded to binary64 once.

| Operation | Inputs | Compared with Boost | Compared with rounded exact |
|---|---:|---:|---:|
| Generalized fraction, both forms | 8,192 | 3.11 × 10⁻¹⁵ | 1.78 × 10⁻¹⁵ |
| Simple convergents | 16,384 | 55,968 identical triples | All canonical quotients and final rationals agree |
| Plain series | 2,202 | 0 | 2.67 × 10⁻¹⁵ |
| Compensated series | 2,202 | 2.67 × 10⁻¹⁵ | 0 |
| Cohen transforms | 5,120 | 4.45 × 10⁻¹⁶ | 1.12 × 10⁻¹⁶ |

The term counts agreed. All tested widths returned identical results
within each policy. Both table operations agreed with separate
evaluations of the columns. For the weighted transform the exact
calculation takes each supplied binary64 value as a rational. Errors
in generating the sequence or truncating its tail are outside this
comparison.

The native tests include an intermediate pole, overflow followed by
cancellation, recovered and unrecoverable range errors, a 4,096-term
recurrence, rejected pushes, signed integer extremes, nonfinite data
after a column has stopped and competing failures in different groups.
The signed rational grid has 6,402 cases. An additional 512 rational
inputs check every prefix by backward evaluation. Binomial expansions
independently check the Cohen weights. The series tests exercise a
user-defined addition policy and the built-in SIMD reduction on dyadic
data whose partial sums are all exactly representable.

## Measurement method

Use the [Intel procedure](review-wave10.md#measurement-method).
The Intel Core Ultra 7 255H has AVX2 on logical P core 3. Use the
powersave governor, the exclusive timing lock, one thread and CPU 3
affinity. Use Mojo 1.3.0 (421b1046) with
`-O3 --fp-mode contract=off -I build` and host defaults. Use G++ 16.2.1
with `-std=c++17 -O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
Rotate process order for three rounds. Each process runs two warmups
and seven measured samples per configuration. Report median ns with
median absolute deviation over 21 samples. Inputs follow the deterministic
index formulas in the panels. The timing loop consumes all estimates
and actual term counts. Input storage and transposition precede timing.

- [Fraction driver](../../benchmarks/continued_fraction.mojo) uses
  4,096 seeds per form and truncation. Both evaluators generate the
  samples inside the timed interval with constant scratch.
- [Convergent driver](../../benchmarks/convergents.mojo) uses the same
  4,096 inputs per denominator as the comparison. Sum p + 3q + 5a for
  every (a, p, q) and consume the record count. Include output allocation
  and destruction. Boost owns a vector of partial denominators, and its
  harness reconstructs p and q during consumption. Kiln stores all three
  fields. This compares the full tasks, with different storage costs.
- [Series driver](../../benchmarks/series_sum.mojo) uses
  max(1, floor(4096 / columns)) repetitions and reports ns per column.
  Plain and compensated callbacks create a fresh list, as does each
  column call. Boost stores a result and count per column. Kiln also
  stores the indicator and status. Relative tolerance is zero for full
  input and 10⁻¹² for adaptive input. Include result consumption.
- [Cohen driver](../../benchmarks/cohen_acceleration.mojo) uses
  4,096 contiguous series or a table with 4,099 columns per length.
  Each starts one Float64 into storage. The table path includes
  allocation of a result per column on each side. The single path
  returns a number with no allocation. Boost constructs coefficients
  inside its evaluation. Kiln specializes the length at compile time.

## Intel observations

The 6,384 retained timing rows passed value and count checks, including
earlier implementations. The largest aggregate floating difference
was 2.73 × 10⁻¹¹. The timings are per result, in ns. Parentheses give
the median absolute deviation.

| Fraction | Width 1 | Width 2 | Boost |
|---|---:|---:|---:|
| b form, 2 terms | 11.105 (0.018) | 11.256 (0.012) | 3.449 (0.011) |
| b form, 18 terms | 98.383 (0.147) | 98.372 (0.169) | 60.006 (0.050) |
| a form, 18 terms | 98.507 (0.258) | 98.940 (0.613) | 61.113 (0.042) |
| Simple, d = 1 | 12.092 (0.081) | 12.126 (0.042) | 8.515 (0.004) |
| Simple, d = 64 | 37.602 (0.246) | 38.379 (0.324) | 27.354 (0.047) |
| Simple, d = 256 | 48.031 (0.262) | 49.145 (0.209) | 34.368 (0.033) |

Neither pair recurrence shows a material two-lane advantage here.
Boost was faster on the common inputs. In a fixed truncation Kiln now
divides only the final two pairs. Previously dividing at every step
took 110.698 (0.144) ns for 18 terms in scalar b form. For two terms,
the new branch costs time compared with 9.546 (0.015) ns previously.
The rational builder keeps signed 128-bit product checks but performs
Euclidean divisions on unsigned 64-bit magnitudes. For d = 64 the
scalar median with wide division was 81.961 (0.381) ns. Switching to
magnitude division and reserving up to four initial records reduced
that to 40.772 (0.758) ns. Handling the first push directly produced
the table above.

| Column sum | Callback | Width 1 | Width 2 | Width 4 | Width 8 | Boost |
|---|---:|---:|---:|---:|---:|---:|
| 3 columns, plain full | 44.72 (0.13) | 48.10 (0.05) | 33.47 (0.05) | 48.26 (0.05) | 48.31 (0.09) | 23.41 (0.04) |
| 1,031, plain full | 43.46 (0.49) | 46.09 (0.07) | 23.77 (0.05) | 14.12 (0.02) | 30.40 (0.01) | 24.57 (0.03) |
| 1,031, plain adaptive | 24.81 (0.10) | 28.56 (0.23) | 40.32 (1.22) | 39.33 (0.12) | 36.67 (0.07) | 11.33 (0.02) |
| 1,031, compensated full | 60.26 (0.34) | 63.56 (0.16) | 45.33 (0.07) | 42.06 (0.13) | 44.37 (0.03) | — |
| 1,031, compensated adaptive | 31.74 (0.04) | 34.79 (0.08) | 55.21 (0.03) | 56.12 (0.06) | 59.66 (4.55) | — |

The full-length path bypasses stop counters. The prior version with
counters took 62.17 (0.07) ns at width four on the 1,031-column plain
full case. Reusing the callback path for width one and scalar tails
also reduces bookkeeping. Adaptive groups incur lane checks and wait
for their slowest series. On this distribution scalar adaptive execution
is faster. The earlier width-eight compensated adaptive implementation
took 45.42 (0.28) ns, also behind scalar. Boost's plain policy is the
direct timing reference only for plain sums.

| Cohen transform | Width 1 | Width 2 | Width 4 | Width 8 | Boost |
|---|---:|---:|---:|---:|---:|
| 8 terms, single | 6.731 (0.015) | 8.132 (0.017) | 5.930 (0.023) | 7.659 (0.023) | 13.230 (0.018) |
| 22 terms, single | 20.093 (0.036) | 22.654 (0.019) | 16.630 (0.016) | 18.191 (0.106) | 37.084 (0.016) |
| 22 terms, table | 27.778 (0.118) | 17.965 (0.006) | 10.340 (0.040) | 10.957 (0.010) | 37.021 (0.022) |
| 40 terms, table | 51.892 (0.195) | 32.138 (0.031) | 18.594 (0.324) | 19.784 (0.009) | 71.196 (0.162) |

The independent-column layout exposes the whole recurrence to SIMD
while preserving each column's addition order. The single-series path
still folds products serially. The table driver omits the cost of
transposition, so use these figures for data already arranged in rows.
Leave width one as the portable default across the four components.

## Integration checks

All 26 tests in the four new runners passed on host and generic
Linux x86-64. The shared correction step also passed 87 regression
tests in six numerical modules. All ten affected examples produced
identical output from source and the package. Eight negative builds
confirmed rejection of invalid fraction, convergent, summation and
transform widths, lengths outside the Cohen range and an incompatible
accumulator. Generic AArch64 code generation succeeded for the
new tests, examples and drivers. Each driver also compiled for
Cortex-A78. AMD and native ARM runs remain pending.

The isolated Intel snapshot passed all 308 test tasks and 306 example
tasks. The 305 suite summaries cover 1,542 cases with no failures or
skips. Three additional assertion-only runners completed successfully.
Formatting left all 1,009 files unchanged. The package measured
4,085,493 bytes, up 50,624 bytes from wave 10. The pre-existing
linked-deque test still warns about an unused loop variable. No new
runner emitted a warning.
