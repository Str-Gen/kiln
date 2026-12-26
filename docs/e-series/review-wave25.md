# E097–E100 · Legendre integrals and Jacobi functions

[API and method](../elliptic-integrals.md) · [Reference procedure](../references.md#legendre-and-jacobi-panels) · [Workloads](../../benchmarks/elliptic_inputs.mojo)

## Accuracy

Set the allowance before testing to `8e−13 * abs(reference) + 4 * 2⁻¹⁰⁷⁴`
for each integral, and absolute 1e−12 per Jacobi component. The
[angle-space Simpson model](../../tests/elliptic_model.mojo) uses
8,192 intervals and compensated addition. Native tests include the
pinned standard library's circular and hyperbolic functions,
identities, quarter periods, tail groups, invalid columns and stored
regressions. A width of 16 failed to compile for each batch family.

The main panel compares six integrals and three Jacobi components on
8,216 rows at widths 1, 2, 4 and 8. All 295,776 comparisons passed
against the 113-bit calculation. Peak error used 1.45% of the allowance
or less. Each width agreed with width one. The ordinary double Boost
results differed beyond the threshold on 304 complete and 216 partial
first-kind values, 456 complete and 410 partial third-kind values,
623 sn, 629 cn and 545 dn values at width one. For example, with
k = 0.8564453125 and u = −21715354648576 the double calculation gave
sn about −0.00611653. The wider reference and Kiln agreed near −0.00275033.

A separate real-arc panel at 210 decimal digits covered 9,600 finite
answers, 930 domain failures and 243 poles. Six early mismatches
for k slightly above one exposed cancellation in 1 − (1/k)².
Computing `((k−1)/k)((k+1)/k)` and reusing the original cos²(phi)
fixed them. The 10,773 final outcomes agreed. At k = 1.0000000037252903,
v = −128 and phi = 1.5707100100491194, the third kind moved from
0.2133166204034811 to within the budget around 0.21331662041791938.

For large phases reduce against a period computed at 750 decimal digits.
All 1,848 component comparisons passed. Carrying the complement through
the inverse sine near ±1 lowered the peak absolute difference from
8.29e−14 to 3.34e−16 or less. These panels give empirical tolerances,
without a correct-rounding guarantee.

## Timing

Run [the benchmark](../../benchmarks/elliptic.mojo) on Linux AMD
Threadripper PRO 9955WX, logical CPU 3, AVX2 and AVX-512F.
Mojo 1.3.0 (421b1046) used default O3 and `--fp-mode contract=off -I src`.
GCC 13.3 used C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
ISA choices and numerical accuracy differ. Compare elapsed costs on this host.

Use shifted inputs from groups 0, 1, 3 and 6, lengths 13, 67 and 1,027.
Allocate and free results inside the timed call. Retain the full list and
consume `abs(x)+x/4` at first, middle and last for every output component.
Rotate widths and take `max(2, 1024 // n)` calls per sample. Use two warmups
and seven retained samples in each of three processes. All 7,056 Kiln
and 1,764 Boost checksums passed a relative 1e−11 plus 1e−321 smoke
comparison. This check covers sampled values only.

Medians ± median absolute deviations in microseconds per 1,027 rows
use group 0 unless indicated.

| Operation | Width 1 | Width 4 | Width 8 | Boost double |
|---|---:|---:|---:|---:|
| Complete first | 7.45 ± 0.01 | 2.51 ± 0.01 | 1.37 ± 0.00 | 5.64 ± 0.01 |
| Partial first | 67.23 ± 0.02 | 23.38 ± 0.01 | 15.91 ± 0.01 | 44.22 ± 0.01 |
| Complete second | 8.16 ± 0.01 | 2.79 ± 0.00 | 1.76 ± 0.00 | 5.70 ± 0.01 |
| Partial second | 118.87 ± 0.03 | 39.99 ± 0.04 | 24.97 ± 0.03 | 96.46 ± 0.04 |
| Complete third | 183.79 ± 0.27 | 57.93 ± 0.03 | 32.92 ± 1.25 | 83.70 ± 0.03 |
| Partial third | 140.11 ± 0.23 | 50.51 ± 0.03 | 32.76 ± 0.02 | 119.15 ± 0.57 |
| Partial third, group 6 | 160.39 ± 0.07 | 159.36 ± 0.22 | 150.49 ± 0.12 | 172.56 ± 0.23 |
| Jacobi triple | 129.44 ± 0.64 | 99.84 ± 1.72 | 114.03 ± 3.32 | 118.38 ± 0.24 |
| Jacobi triple, group 3 | 202.50 ± 1.44 | 180.37 ± 1.88 | 184.17 ± 3.31 | 123.94 ± 0.67 |

The initial complete first and second kinds used symmetric forms and
took 70.96 and 137.51 µs at width one. The arithmetic-geometric mean
removes general duplication work in these cases. Phase reduction and
large negative characteristics still require individual lane work.
Widths above four can cost more on the Jacobi workload.

## Build and verification

Staged source `bfe2e3a8ec3b3ac680125470054a37d33e8ce389` used the
unchanged lock. The 1,261 files needed no formatting changes.
The package grew by 50,993 bytes to 5,040,384. The benchmark text
measured 171,515 bytes. The four focused test runners and four examples
compiled and ran in 4.7 s from source and 4.5 s against the package.
On AMD all 364 runners and 362 examples passed, with 1,863 cases in
361 summaries and three additional assertion programs. Generic x86-64
ran all 11 new tests. The eight clients and benchmark also compiled
for generic Linux AArch64. ARM execution and Intel verification remain
outside this wave.
