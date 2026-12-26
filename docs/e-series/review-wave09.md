# E033–E036 · Polynomial contracts and measurements

The four [polynomial assignments](../../prompts/e-series.md#wave-9--polynomials)
share coefficient order and arithmetic policies. The next group covers
[real roots](../../prompts/e-series.md#wave-10--root-finding).

* [Owned polynomials](polynomial.md) trim high zeros and use Horner for
  single-point evaluation. The tests include checked integers, finite
  floating point and an independently defined coefficient type.
* [Division](polynomial-divmod.md) and [monic GCD](polynomial-gcd.md) require
  an exact field. Both specialize the same in-place cancellation routine.
  GCD omits quotient allocation. Reconstruction and remainder degree are
  stronger checks than agreement on selected evaluations.
* [Estrin](estrin.md) accepts fixed arrays, including zero-length arrays.
  A scalar policy can report failure at each arithmetic step. The Float64
  batch path instead evaluates an independent point per lane and checks
  the final vector for finiteness. Scalar tails preserve the operation order.

## Native checks

Intel Core Ultra 7 255H, Linux x86-64, Mojo 1.3.0 (421b1046), Pixi 0.85.0.
The lock SHA-256 remains
`0ae459070d51a45477a99c4139bfee34b8b9108f7417c0814664321f84b04aa0`.
Use `pixi run --offline --locked` with `fmt`, `build`, `test` and `example`.
The isolated source snapshot includes the four maintained benchmark drivers
and excludes external checkouts. Builds ran in a local network namespace.

The clean suite ran 300 test tasks. The 297 TestSuite summaries reported
1,490 passing cases with zero failures and zero skips. The three standalone
tree checks also passed. All 298 example tasks succeeded. The original
snapshot directory sat under a Git ignore rule, so formatting was checked
on the worktree and separately on a clean export outside that rule.

All 22 focused tests passed on the host and again with
`--target-cpu x86-64`. Each example produced the same stdout from source
and from an independent optimized consumer using `-I build`. Five compile
checks rejected a composite modulus in two contexts, integer and floating
division policies, and width three. An input length of 129 tests an odd
carry at the expansion threshold. Lengths 130 and 259 exercise looped
levels and transitions to compile-time expansion.

All four tests, examples and drivers produced generic AArch64 Linux
objects with `--target-triple aarch64-unknown-linux-gnu --target-cpu generic --emit object`.
Drivers also compiled for `cortex-a78`. The Estrin driver disassembly
includes two-lane Float64 adds and multiplies. These checks cover code
generation. Native AMD and Apple execution of this revision remain pending.

## Reference comparisons

The [reproduction procedure](../references.md#polynomial-panels) fixes the
data and acceptance criteria. The 3,072 arithmetic, 1,792 division and
1,024 GCD records matched byte for byte. The GCD comparison uses Boost's
internal Euclidean routine with an external field adapter and monic
normalization. For Estrin, all 20,640 keyed values were finite and the
largest absolute difference was zero. All 2,163 timed rows matched their
corresponding checksums. Agreement covers these inputs and the specified
rounding configuration.

## Measurements

The launch machine used logical CPU 3, a performance core with AVX2, one
thread and the powersave governor. Use `mojo build -I build -O3 --fp-mode contract=off`
and GCC 16.2.1 with `-std=c++17 -O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
Each program ran three times, reversing order on the middle run, with two
warmups and seven measured samples per configuration in each process.
Entries are the median and median absolute deviation in parentheses for
21 observations, in nanoseconds per operation. The
[driver procedure](../references.md#polynomial-timings) gives exact sizes,
repeat counts, deterministic inputs, consumed results and allocation costs.

| Operation | Input lengths | Kiln | Boost |
|---|---|---:|---:|
| Multiply | 4 × 4 | 47.05 (7.33) | 19.20 (3.73) |
| Multiply | 16 × 16 | 267.00 (38.78) | 142.12 (28.93) |
| Multiply | 64 × 64 | 3599.88 (10.69) | 2962.31 (599.38) |
| Divide | 8 by 4 | 93.62 (3.51) | 135.21 (12.59) |
| Divide | 32 by 16 | 350.04 (1.59) | 788.54 (46.45) |
| Divide | 64 by 32 | 1023.56 (1.81) | 2046.34 (2.96) |
| GCD | Common factor length 4 | 102.41 (4.28) | 160.42 (0.41) |
| GCD | Common factor length 16 | 140.34 (1.29) | 351.32 (0.65) |
| GCD | Common factor length 64 | 311.44 (1.44) | 1081.81 (9.81) |

Integer multiplication in Kiln checks every intermediate. All benchmark
operands stay within the shared domain. Field timings depend on the adapter,
inversion count and degree sequence. This GCD family has large common factors
and few division steps.

The next table samples the Estrin panel in nanoseconds per point. Rows
include allocation of a fresh output and summation of its contents.
The Boost column uses its fixed-size scalar evaluator at each point.

| Coefficients | Points | Width 1 | Width 2 | Width 4 | Width 8 | Boost |
|---:|---:|---:|---:|---:|---:|---:|
| 3 | 4099 | 2.86 (0.01) | 0.87 (0.01) | 0.68 (0.00) | 0.65 (0.01) | 0.62 (0.06) |
| 16 | 17 | 5.22 (0.01) | 2.35 (0.01) | 2.11 (0.02) | 1.99 (0.02) | 1.91 (0.00) |
| 16 | 4099 | 4.79 (0.01) | 1.59 (0.00) | 1.11 (0.02) | 1.04 (0.00) | 2.22 (0.00) |
| 33 | 4099 | 6.08 (0.01) | 2.85 (0.01) | 1.70 (0.00) | 1.59 (0.01) | 17.74 (0.00) |
| 128 | 1 | 63.67 (0.24) | 63.25 (0.18) | 64.24 (0.20) | 62.91 (0.10) | 31.98 (0.27) |
| 128 | 17 | 16.38 (0.04) | 11.46 (0.06) | 9.21 (0.06) | 8.54 (0.06) | 24.77 (0.04) |
| 128 | 4099 | 14.28 (0.01) | 9.23 (0.06) | 6.46 (0.07) | 5.51 (0.04) | 24.69 (0.23) |

Larger batches benefit from vectorizing across points. A single point
cannot fill a multi-lane vector. For 128 coefficients, direct checked
scalar evaluation without a batch allocation took 110.77 (0.11) ns,
compared with 25.01 (0.22) ns for Boost. The direct and batch entry
points have different validation costs. The scalar default keeps the
choice explicit.

## Compile-time expansion

The batch evaluator expands up to 64 independent pairs per level.
A larger level loops until the reduction reaches that threshold.
With 128 coefficients, 4,099 points and width four, an exploratory
paired run measured 26.44 ns per point with unexpanded inner loops and
7.23 ns with full expansion. The final cap bounds the generated code
for longer arrays. For this driver's fixed set of lengths and widths
the executable text grew from 69,225 to 87,297 bytes. Array scratch
remains bounded by ceil(n/2) vectors. The choice should be retested
on other targets before changing defaults.
