# E093–E096 · Real symmetric elliptic integrals

[API and method](../carlson.md) · [Reference procedure](../references.md#symmetric-elliptic-integral-panels) · [Benchmark](../../benchmarks/carlson.mojo)

## Numerical checks

For finite reference value v the agreed absolute allowance is
`2e−13 * abs(v) + 4 * 2⁻¹⁰⁷⁴`. For a negative fourth argument of RJ
add `2e−13 * 3RF/(max(x,y,z)+abs(p))`. This scale covers cancellation
near a zero. The allowance was fixed before measuring. Overflow is a
separate outcome.

All 180,752 values at widths 1, 2, 4 and 8 met the allowance against
Boost.Math at 113 bits. The largest error used less than 0.54% of it.
The final outputs also agreed bit for bit between widths on this panel.
Sorting the three radicands before branching on the sign of p removed
last-bit changes when a positive lane shared a block with a negative one.

On the same 11,297 points Boost with ordinary double arguments produced
755 nonfinite RJ values. Among finite results 279 RC, 44 RD and 814 RJ
differed from Kiln by more than the comparison threshold at width one.
For example RC at x ≈ 2.50115·10⁻²⁹⁹ and y ≈ −4.88213·10²⁸ rounded to
zero in the double reference. Both Kiln and the wider calculation gave
about 1.02438·10⁻¹⁷⁸. The double reference timings for RJ on the
common-scale panel are excluded because their checksums disagreed.

An additional 49,152 scalar inputs per operation included the smallest
subnormals, maximum finite values and mixed signs. Initially 118 finite
negative-p RJ comparisons exceeded the allowance. For 156 difficult
or control inputs the reference was recomputed at 750 decimal digits.
For example, at `x=2⁻³¹⁵, y=2⁻¹⁰⁷, z=2³⁶, p=−2⁻²¹¹` the 113-bit
calculation lost the remainder and returned zero. The old Kiln
transformation gave 2³⁸. Both the new pole subtraction and the
750-digit reference give about −4.200499762282094·10⁻¹⁵.
All 196,608 final comparisons passed, including 9,738 RD and 9,038 RJ
overflows. Overflow checks compare error category, irrespective of sign.
No correctly rounded guarantee follows from these panels.

The 13 native tests use the pinned standard library for elementary
identities, plus a separate [Simpson calculation](../../tests/carlson_model.mojo)
with `t = u⁻²−1`. They also check symmetry, homogeneity, exact reductions,
pole and shape errors, offset tails and the high-precision regressions.
Width three was rejected for each of the four batch functions.

## AMD measurements

Linux AMD Ryzen Threadripper PRO 9955WX, logical CPU 3, AVX2 and
AVX-512F. Build with Mojo 1.3.0 (421b1046), default O3,
`mojo build --fp-mode contract=off -I src benchmarks/carlson.mojo`.
GCC 13.3 used C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
This compares two native builds with different ISA choices.

Use the first 13, 67 or 1,027 shifted inputs of each
[workload](../../benchmarks/carlson_inputs.mojo). Allocate, compute,
consume and release each result. Keep the whole list live and sum
`abs(x)+x/4` at first, middle and last. Rotate Mojo widths. Run
`max(2, 1024 // n)` invocations per sample, two warmups and seven
retained samples in each of three processes. All 6,048 final Kiln checksums
matched the scalar workload, as did 1,449 of 1,512 Boost checksums.
The 63 exceptions are the excluded RJ comparison above.

Medians ± median absolute deviations are in microseconds per batch.

| Operation | n | Width 1 | Width 4 | Width 8 | Boost double |
|---|---:|---:|---:|---:|---:|
| RC | 1,027 | 27.67 ± 0.02 | 9.15 ± 0.01 | 4.92 ± 0.01 | 9.82 ± 0.01 |
| RF | 1,027 | 60.63 ± 0.03 | 17.93 ± 0.03 | 9.44 ± 0.01 | 32.30 ± 0.07 |
| RD | 1,027 | 63.37 ± 0.03 | 18.99 ± 0.01 | 10.41 ± 0.01 | 55.93 ± 0.02 |
| RJ | 13 | 1.32 ± 0.00 | 0.55 ± 0.00 | 0.32 ± 0.00 | 0.78 ± 0.00 |
| RJ | 1,027 | 106.89 ± 0.07 | 41.09 ± 0.03 | 22.79 ± 0.01 | 61.58 ± 0.05 |
| RJ, common scale | 1,027 | 115.64 ± 0.10 | 50.97 ± 0.02 | 32.79 ± 0.02 | excluded |
| RJ, mixed scales | 13 | 3.27 ± 0.00 | 2.15 ± 0.00 | 2.66 ± 0.00 | 4.80 ± 0.01 |
| RJ, mixed scales | 1,027 | 276.24 ± 0.36 | 171.37 ± 0.21 | 138.44 ± 0.43 | 346.71 ± 0.21 |
| RJ, negative p | 1,027 | 197.20 ± 0.15 | 64.32 ± 0.06 | 34.11 ± 0.01 | 107.81 ± 0.08 |

Separating exponents on every negative-p lane initially took 6,541.46 µs
at width one for 1,027 points. Ordinary signed groups now use vector
arithmetic. The extra range checks also raised the corresponding
ordinary positive time from 96.83 to 106.89 µs. Width four beat eight
on short mixed-scale inputs. Keep width one as the portable default.

## Reuse and build cost

E081–E096 share typed errors, tail handling and exponent scaling.
The symmetric forms share one duplication kernel specialized by form
and width. The E093–E096 benchmark text measured 182,513 bytes.
The packaged library grew by 43,654 bytes from wave 23 to 4,989,391.
The focused four runners and four examples built and ran from source
in 5.1 s with four workers, and from the package in 4.8 s with five.
These are elapsed compilation plus execution times on this host.

Staged source `ccb4e204da4126a28d994df07ea4e0d2832ddd4a` used the
unchanged Pixi lock. Formatting kept all 1,247 files unchanged.
All 360 test runners and 358 examples passed on AMD. The 357 summaries
reported 1,852 passing cases. Three additional programs use assertions.
Generic x86-64 binaries also passed the 13 new tests. The four tests,
four examples and benchmark compiled for generic Linux AArch64.
No ARM execution or Intel verification is claimed for this wave.
