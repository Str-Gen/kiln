# E065–E068 · Model checks

The [public contracts](../model-checks.md) share the sample statistics
representation, compensated lane totals, rank ordering, binary scaling
and direct normal tails. Ordinary and multiple-neighbor dependence
are distinct operations. A caller must explicitly supply the number
of neighbors for the latter.

## Accuracy

The [Boost protocol](../references.md#model-check-panels) fixes the
headers, modes, seed, error limit and raw emission order within a row.
The following counts include every comparison at widths 1, 2, 4 and 8.
Values are maximum |x−y|/(1+|y|) over all returned fields. All rows
passed the 3×10⁻¹² bound on the Intel launch machine.

| ID | Boost inputs | Native rows | Against Boost | Independent model |
|---|---:|---:|---:|---:|
| E065 least squares | 4,096 | 16,384 | 9.00×10⁻¹⁵ | 1.07×10⁻¹⁵ |
| E066 rank dependence | 6,144 | 24,576 | 0 | 0 |
| E067 normality | 2,048 | 8,192 | 3.74×10⁻¹³ | 1.25×10⁻¹⁴ |
| E068 signal statistics | 3,072 | 12,288 | 5.20×10⁻¹⁵ | 5.87×10⁻¹⁶ |

Input counts include repeated parameters under distinct mode keys.
The E068 crest rows compare with two norm ingredients. The ignored
records are `profiling/E0NN/intel/{mojo,boost}.csv` for NN in 65…68.
The files are space-delimited.

| ID | Native SHA-256 | Boost SHA-256 |
|---|---|---|
| E065 | `6a986acb86a7e30d592b565f80da8ac9cbf9f38c7f68ae401bb24a0add1af1f9` | `b0b8a2eeb1cf156dc358bfc1f5d8260a20ff3929a6640e971790570610e9b87a` |
| E066 | `442c2525ec90ceffebf3813f3c8b6274a176e3bdc841913a2a9743cc843e30e4` | `1ca928e63fa463689a0c06d1ba4a913f86c1fdda0c211d724a246e81e87fdc4b` |
| E067 | `1712106ff3802199a33f4e3d8890b5a9c44fc8b604a616191cacb2cc882fcf82` | `be268eaee8e4959fba7accb0765f79c16c2a654499d72fe47637fa0a220df466` |
| E068 | `5311ab81e5071366b2935efbbfd941fd7f4945d1b8ae57da75254725ae48591a` | `aa50e7de742f6d0f9241df2d09c6bed0fdb318fbf4b5cda8c02aec661182b2d3` |

The independent checks use exact integer moment determinants, explicit
right-neighbor minima with padded suffixes, and integer energy sums.
For E067 integrate the power series of exp(−t²/2) term by term from
0 to the standardized observation. Use 55 decimal digits and stop
below an absolute term of 10⁻⁴⁹. Compute the two logarithms and
weighted sum at that precision. The data in this panel stay within
the region where this series gives sufficient digits.

### Challenging scales

The regression and signal panels each include a second check of
4,096 series at four widths. Generate the same UInt64 recurrence as
the raw inputs, advancing before each draw. Start with state 1477901
for E065 and 9117817 for E068. Per panel k starting at zero draw,
in order, n = 3 + (high 32 bits mod 29), two binary64 words a,b
and two powers of two S,T with exponents (high 32 bits mod 1981)
−1010. For every position draw two more words u,v. For any word
used as binary64 bits, change an all-ones exponent to 2046. Define
p and q as the high 32 bits of u and v modulo 1024, minus 511.
Use k modulo four for regression and modulo six for signal data.

| Remainder | Pair |
|---|---|
| 0 | u and v as binary64 words |
| 1 | (2⁴⁸+p)S and (2⁴⁸+q)T |
| 2 | pS and qT with a at the first left position and b at the second right position |
| 3 for E068 | 2⁵⁰+p and 2⁵⁰+p+q |
| 4 for E068 | p and q |
| Other | pS and qT |

An initial generator allowed the 2⁴⁸ offset to overflow. The corrected
exponent range and explicit finite-input checks apply to both panels.
Preserve the bits and express each input as an integer times 2⁻¹⁰⁷⁴.
Compute regression determinants and power ratios as integer fractions
before rounding. Check overflows and zero results explicitly. Allow
5×10⁻¹² relative error plus two minimum subnormals, with denominator
at least one for dB. The largest observed relative errors were
5.97×10⁻¹⁴ for R² and 2.13×10⁻¹⁴ for centered dB.

## Timing protocol

Use the Intel Core Ultra 7 255H with AVX2, powersave, one process at
a time on P core 3. Use Mojo 1.3.0 (421b1046), G++ 16.2.1 and the
[recorded flags](../references.md#inference-panels). Start with a
separate warmup of each native executable. Measure three rounds,
running native first in the first and third rounds. Each process
discards two samples and keeps seven. Rotate the first width on each
sample. Use [the shared driver](../../benchmarks/inference_timing.mojo)
and equivalent C++ timing. Call each operation max(2,⌊4096/n⌋) times
per sample. Verify positive finite timings, complete unique keys and
normalized checksum differences below 10⁻⁹. Compiler barriers consume
both results t and p. Sum |t|+t/8+p across repetitions. Report time
per call. Ignore compilation, input construction, I/O and warmups.

Use n = 7, 67, 1027, 16387 and input j = 1 or 14 with the same
generation and mode definitions as the comparison.

- [Regression](../../benchmarks/linear_regression.mojo) consumes
  intercept and slope+8R². Include validation, fitting and any
  determinant refinement.
- [Rank dependence](../../benchmarks/chatterjee.mojo) consumes the
  coefficient and zero. Include validation, ranking, all allocations
  and the reduction. Inputs have ordered predictors. Input 1 has
  descending responses, input 14 has scrambled responses.
- [Normality](../../benchmarks/anderson_darling.mojo) consumes A² and
  zero. Supply preordered samples to both implementations. Fit
  parameters inside the measured operation for mode 0.
- [Signal statistics](../../benchmarks/signal_statistics.mojo)
  consumes the linear ratio and dB. In C++ calculate the ratio once
  and take 10 log₁₀ of that result. The native-only crest measurement
  consumes the factor and zero. Check it against integer peak and
  energy sums.

### Intel medians

Use the median of each process's seven samples, then the median
of the three process medians in nanoseconds per call. The right
column gives the range of paired width 1 / width 8 ratios for
the three processes. Each row uses n = 16,387 and j = 14.
All 12,432 samples passed, with worst normalized checksum
difference 1.68×10⁻¹² or less.

| Operation | 1 | 2 | 4 | 8 | Boost | 1 / 8 |
|---|---:|---:|---:|---:|---:|---:|
| Fit, noisy line | 136,218.0 | 54,998.5 | 27,639.0 | 23,190.0 | 104,778.0 | 5.49–5.89 |
| Fit, exact line | 136,253.0 | 54,960.0 | 27,657.0 | 23,146.5 | 104,771.0 | 5.88–5.89 |
| Fit, constant | 82,808.5 | 21,324.0 | 10,693.5 | 7,206.0 | 104,768.5 | 11.46–11.50 |
| Fit, unrelated | 136,164.0 | 54,968.0 | 27,647.0 | 23,162.5 | 104,779.5 | 5.87–5.88 |
| ξ | 625,697.0 | 601,759.5 | 595,935.0 | 592,153.0 | 1,645,683.0 | 1.05–1.06 |
| M = 1 | 606,263.5 | 586,459.5 | 576,340.0 | 574,684.0 | 1,646,220.5 | 1.05–1.08 |
| M = 16 | 764,932.5 | 671,515.0 | 631,118.0 | 625,549.5 | 1,720,586.0 | 1.21–1.22 |
| M = 17 | 759,384.5 | 688,718.0 | 629,089.0 | 627,841.5 | 1,708,481.0 | 1.20–1.24 |
| M = 257 | 777,370.5 | 747,076.5 | 737,909.0 | 735,596.5 | 2,564,788.0 | 1.03–1.06 |
| M = 1024 | 975,060.5 | 881,911.0 | 824,605.5 | 835,994.0 | 5,087,045.5 | 1.17–1.18 |
| A², fitted | 79,228.0 | 30,942.5 | 17,053.0 | 14,802.5 | 166,486.0 | 5.35–5.36 |
| A², supplied | 10,506.0 | 6,522.0 | 4,888.0 | 4,763.5 | 102,056.0 | 2.19–2.23 |
| SNR | 8,191.0 | 3,481.0 | 1,992.0 | 1,809.5 | 7,129.5 | 4.52–4.53 |
| Centered SNR | 8,000.5 | 4,401.5 | 2,477.5 | 2,266.5 | 14,479.0 | 3.52–3.54 |
| Crest factor | 16,083.5 | 8,041.0 | 4,042.0 | 2,052.0 | — | 7.83–7.84 |

For n = 7 on the same input family, setup and tails can dominate.

| Operation | 1 | 2 | 4 | 8 | Boost | 1 / 8 |
|---|---:|---:|---:|---:|---:|---:|
| Fit, noisy line | 74.3 | 66.6 | 116.0 | 221.3 | 25.0 | 0.34–0.34 |
| ξ | 117.1 | 120.0 | 123.6 | 124.9 | 58.5 | 0.93–0.94 |
| A², fitted | 520.0 | 310.6 | 360.0 | 579.3 | 129.8 | 0.90–0.90 |
| SNR | 14.6 | 18.3 | 57.7 | 96.3 | 8.5 | 0.15–0.15 |

The runs use prebuilt inputs and include all output and scratch
allocation. Large sorted samples save the O(n) sort copy for
normality. The rank routines still need O(n) storage for indices,
ranks and sorting. Iterating scores and the power calculations keep
O(width) live accumulators. Regression can additionally allocate
bounded multiword temporaries during exact refinement. These timings
describe the given distributions. They do not predict the cost of
a workload dominated by such refinements or by unsorted normal samples.

### Paired experiments

Before promoting the changes, put all alternatives for each operation
in the same executable. Use the same timer, flags, warmups, repetitions
and three-process schedule, adding n = 257 and using widths 1, 4 and 8.
Rotate the first version for each sample. Require complete keys and
normalized checksum differences below 3×10⁻¹². All 27,720 samples passed.
The largest difference was 6.82×10⁻¹⁶. Store these runs as
`variants-final-{1,2,3}.csv` alongside `final-{mojo,boost}-{1,2,3}.csv`
in the respective Intel directories. Ranges below compare each original
process median to its candidate median at width 4.

- **Ranks.** Start with comparison sorting, direct shifts at M ≤ 16
  and a Fenwick tree over individual positions above 16. Test skipping
  ordered coordinates and sorting two 32-bit halves by stable radix.
  With ordinary ξ at n = 67 the ratios were 0.655–0.669 for descending
  responses and 0.880–0.911 for scrambled responses. At n = 257 they
  were 1.183–1.219 and 1.121–1.162. Use a comparison sort below 256.
  The large scrambled case at n = 16,387 gave 3.965–4.087.
- **Window sizes.** With the new sort, test the original window,
  direct shifts throughout, packed bits with a tree per word, and
  packed bits with SIMD population counts over intervening words.
  Try M in 1, 16, 17, 64, 257 and 1024 when M ≤ n. At n = 16,387,
  j = 14 direct shifts gave 4.807–5.221 at M = 17 and 0.878–0.889
  at M = 1024. The packed scan gave 4.750–4.805, 4.281–4.463 and
  3.909–3.934 at M = 64, 257 and 1024. Use direct shifts below 32,
  then scan through 1024. A tree of word populations bounds work for
  unbounded M.
- **Fixed normal.** Start with one observation per lane. On uniform
  groups compare evaluating a single run at once with packing one run
  per lane. Also try grouping unconditionally. Select packed runs when
  the first and last group values match. At n = 16,387, j = 1 and 14,
  the selected variant gave 78.431–78.861 and 60.284–61.475. Add
  i/2²⁰ to each sorted xᵢ as distinct controls. Their ratios were
  0.999–1.003 and 1.001–1.005. Unconditional grouping gave 0.933–0.939
  and 0.938–0.943 on these controls. At n = 7 the selected variant
  gave 0.922–0.931 on the original samples.
- **Power.** Compare always normalizing, trying direct energies with
  compensation every group and trying them with up to 16 groups
  between corrections. Select the last policy with the
  [scale and cancellation checks](../model-checks.md#e068--power-and-peaks).
  At n = 16,387 and j = 14 the ratios were 7.032–7.045 for SNR,
  8.709–8.787 for centered SNR and 2.067–2.072 for crest factor.

### Integration

GNU `size` reports 61,469, 82,891, 76,037 and 85,236 text bytes for
the four final Intel benchmark executables in ID order. The package
grew by 61,998 bytes since wave 16. Rank keys and stable ordering
also serve Spearman correlation. Regression reuses the exact product
bins and dyadic representation. Normality shares the normal tail
factor and compensated reductions. Keep the bounded moving-window
index private until a second caller needs its update and query order.

On Intel the 26 new tests passed together with 124 related cases.
Twelve invalid specializations were rejected. Eighteen examples gave
identical output from source and the compiled package. Generic x86-64
passed 120 cases and an additional replay of 62 affected cases.
Cross-compilation covered generic AArch64, Cortex-A78 and Zen 5.
Native execution on blue1 remains pending.

The clean Intel suite matched the source manifest before and after
validation. Formatting left 1,118 files unchanged. The package built
to 4,526,290 bytes. All 332 test tasks passed, including 1,697 cases
in 329 summaries and three standalone assertion programs. All 330
examples ran. The existing unused loop variable warning in the
linked deque test remains.
