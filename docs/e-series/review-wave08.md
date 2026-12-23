# E-series review after eight waves

The [eight groups through E032](../../prompts/e-series.md#wave-8--weighted-sampling)
cover integer policies, fixed-size geometry, random engines and continuous
sampling. The next group is [polynomials](../../prompts/e-series.md#wave-9--polynomials).
The [four-wave report](review-wave04.md) describes the earlier Apple results.

## Reuse and API

* E017–E024 separate engine state from transformations. `RandomWordEngine`
  states a range at compile time. `random_bits` handles offsets, rejection
  and packing once for the adapters and samplers. A caller can replay from
  a copied engine or inject a scripted stream.
* E025–E028 distinguish [seed expansion](seed-sequence.md) from point
  sequences. [Sobol](sobol.md) and [Niederreiter](niederreiter.md) share
  digital-net stepping. [Faure](faure.md) needs its own prime-base digits.
* E029 adds a [triangular law](triangle-sampler.md). The earlier categorical
  proposal overlapped the discrete alias table. [Constant](piecewise-constant.md)
  and [linear](piecewise-linear.md) densities now share validated scaled
  masses, prefix search and endpoint semantics. A mass too small to
  represent raises before the exponent can leave the range supported by
  `ldexp`. Interpolation near the upper endpoint uses the remaining distance.
  Regression tests cover both failures and inversion of a falling line
  with a probability of 10⁻³⁰⁰.
* [Uniform directions](sphere.md) use the same word interface. The array
  dimension and SIMD width are static. Only the normal-pair transform in
  dimensions four and above needs a vector implementation. The scalar tail
  consumes the same words at every width, including an odd final coordinate.

## Validation

Intel Core Ultra 7 255H, Linux x86-64, Mojo 1.3.0 (421b1046), Pixi 0.85.0.
The committed lock retains SHA-256
`0ae459070d51a45477a99c4139bfee34b8b9108f7417c0814664321f84b04aa0`.
Use `pixi run --offline --locked` with `fmt`, `build`, `test` and `example`.
The two E-series subsets are `test-e-series` and `example-e-series`.
Run all four sampling examples from source, then compile them independently
with `mojo build -I build -O3 --fp-mode contract=off` and compare stdout.
These checks ran in a local network namespace with no external interfaces.

All 296 test tasks and 294 examples passed. The 293 TestSuite runners
reported 1,468 passing cases with no failures or skips. Three additional
tree checks use standalone runners. Each of the four sampling examples
gave identical output from source and from the precompiled package.

The four sampling tests also ran as generic x86-64 executables. The
zero-dimension and width-three sphere cases failed to compile with the
intended diagnostics. Cross-build each sampling test, example and benchmark
with `mojo build -O3 --fp-mode contract=off -I src --emit object --target-triple aarch64-unknown-linux-gnu --target-cpu generic`.
The benchmark objects also built for `cortex-a78`. Check the ELF machine
field with `readelf -h` and vector instructions with `llvm-objdump -d`.
The sphere objects contain two-lane Float64 operations including vector
square roots and multiplies. These checks cover code generation. Native
ARM64 and AMD execution for this revision remain pending.

## Reference comparisons

Use the [sampling panels](../references.md#continuous-sampling-panels)
and the [E029 inverse and frequency protocol](triangle-sampler.md).
The pinned Boost.Random comparison ran separately with GCC 16.2.1.
All 5,120 aligned triangular inverse values agreed within 5.56·10⁻¹⁶.
The maximum absolute count errors against the analytic integrals were

| Law | Kiln | Boost | Per-bin limit |
|---|---:|---:|---:|
| Triangle | 135.67 | 166.00 | 650 |
| Piecewise constant | 145.40 | 109.40 | 650 |
| Piecewise linear | 145.40 | 152.40 | 650 |

Every zero-mass bin was empty. Across the 30 bin counts for each piecewise
law, maximum pairwise differences were 161 and 284, respectively. The 18
sphere rows passed. Maximum absolute coordinate means were 0.00493 and
0.00580, second moment errors 0.00146 and 0.00231, and squared-norm errors
6.67·10⁻¹⁶ or less on both sides. These are checks on specific streams.

## Measurements

Single thread on logical CPU 3, a performance core with AVX2, under the
existing powersave governor. Setup and seeding precede each timed region.
Each row reports median nanoseconds per draw with median absolute deviation
in parentheses, over three runs of two warmups and seven measurements.
Results include generating the random words and accumulating the checksum.
Kiln owns contiguous prefixes and optional normalized density pairs.
Neither piecewise draw allocates. The sphere result has fixed-size storage.
Boost uses its own table and result storage. Engine consumption differs.

| Distribution and panel | Kiln | Boost |
|---|---:|---:|
| Constant 0 | 9.51 (0.15) | 9.32 (0.07) |
| Constant 1 | 10.89 (0.03) | 7.51 (0.02) |
| Constant 2 | 3.39 (0.01) | 8.38 (0.06) |
| Linear 0 | 16.84 (0.08) | 13.12 (0.04) |
| Linear 1 | 11.50 (0.04) | 7.79 (0.05) |
| Linear 2 | 19.03 (0.04) | 13.22 (0.03) |

| Dimension | Width 1 | Width 2 | Width 4 | Width 8 | Boost |
|---:|---:|---:|---:|---:|---:|
| 1 | 2.26 (0.01) | — | — | — | 4.54 (0.01) |
| 2 | 43.72 (0.76) | — | — | — | 13.89 (0.27) |
| 3 | 48.70 (0.19) | — | — | — | 15.02 (0.16) |
| 8 | 283.78 (0.78) | 126.49 (2.64) | 101.69 (0.10) | 283.68 (0.80) | 69.24 (0.28) |
| 17 | 620.92 (0.71) | 276.11 (3.86) | 237.60 (0.20) | 365.51 (1.31) | 136.55 (0.44) |
| 64 | 2200.15 (1.57) | 831.79 (3.97) | 686.30 (6.72) | 1194.93 (127.54) | 472.93 (1.52) |
| 65 | 2271.09 (2.67) | 900.85 (2.82) | 762.02 (7.41) | 1357.41 (4.99) | 480.47 (0.69) |

### Sphere cycles

The clock varied during these runs, so also count user-mode cycles with
one dimension and width per invocation. Build the [driver](../../benchmarks/sphere.mojo)
at `-O3 --fp-mode contract=off`. Use `-I build` for the native target,
or rebuild from `-I src` with `--target-triple x86_64-unknown-linux-gnu --target-cpu x86-64`
to exercise the generic target on the same host. For example, run
`taskset -c 3 perf stat -e cpu_core/cycles/u,cpu_core/instructions/u -- ./sphere 64 4`.
Divide the cycle count by 9 × 32,768 and take the median over three
invocations. This includes warmups, seeding, process startup, validation
and printing. The wall-clock table above excludes those costs.

| Dimension | Native scalar | Native width 4 | Generic scalar | Generic width 2 |
|---:|---:|---:|---:|---:|
| 8 | 669 | 257 | 774 | 401 |
| 17 | 1,443 | 563 | 1,657 | 877 |
| 64 | 5,065 | 1,590 | 5,813 | 2,686 |
| 65 | 5,226 | 1,758 | 5,991 | 2,866 |

At 64 coordinates the native width used 69% fewer cycles than the scalar
sampler. The generic width saved 54% on the same machine. Width eight
cannot fill a single block at d = 8. The implementation then uses the
scalar tail for the whole draw. Width one stays the portable default.

The initial version applied standard sine and cosine to packed angles.
The native executable still called scalar `sincos` within full blocks.
For d = 64 it used 4,221 cycles at width four. Two interleaved polynomial
recurrences reduced that to 2,410 before unrolling the input and output
loops. The same transform with the pinned standard library's fused Horner
evaluator took 2,408 cycles. On generic x86-64 the fused version emitted
extra software FMA calls and took 6,399 cycles at width two, versus 4,545
for separate arithmetic before unrolling. The final implementation uses
separate arithmetic and bounds unrolling by the target's register width.

Check the angle transform independently on the 53-bit grid just beside
each eighth of a turn, a uniform sweep with step 2⁻¹⁷ and 131,072 more
draws with seed 20261223. At widths 2, 4 and 8 the maximum absolute
coordinate error against scalar sine and cosine was 7.22·10⁻¹⁶, below
1.5·10⁻¹⁵. The largest squared-length error was below 3.34·10⁻¹⁶,
against a limit of 10⁻¹⁵. Timings and error limits here apply only to
these inputs and builds. Raw runs are kept under `profiling/`.

## Package cost

Build the library with `pixi run --offline --locked build`, including Pixi
startup and excluding installation. Discard one warmup, then alternate build
order over three repetitions on the same host. Package sizes use the byte
length of `build/datastructures.mojoc`.

| Revision | Wall time in seconds | Median | Package bytes |
|---|---|---:|---:|
| E016, `d345b10` | 10.89, 11.01, 11.00 | 11.00 | 3,614,314 |
| E030, `69fe87a` | 11.93, 11.76, 12.08 | 11.93 | 3,906,891 |
| E032 | 12.15, 11.91, 12.12 | 12.12 | 3,924,138 |

Relative to the merged E030 baseline the two new samplers and shared
fixes added 17,247 package bytes (0.44%). Build times overlapped.
The E016 comparison also includes other work merged since that revision.
Reassess after wave 12.
