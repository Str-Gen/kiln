# E313–E316 · Adaptive Rosenbrock integration

[Contracts and proofs](../rosenbrock-control.md) · [Boost.Odeint panels](../references.md#boostodeint-adaptive-rosenbrock-steps) · [Driver](../../benchmarks/rosenbrock_control.mojo)

## Evidence

Against the E192 time-derivative policy, 1,146,915 stage
and endpoint values and 180,229 scaled errors and norms
passed. There were 20,594 identical controller decisions
including 4,210 rejections. All 248,537 trajectory values
and 368,784 interpolation and derivative pairs met their
declared budgets. The [reference notes](../references.md#boostodeint-adaptive-rosenbrock-steps)
give the fixtures and error limits. Native checks include
backward steps, analytic stiff decay, rejected or failed
attempts followed by recovery, extreme exponents, ownership
and the consistency of derivatives with a cubic. A large
finite slope first failed when an intermediate sum overflowed
at h = 1. Retrying the numerator at one eighth scale keeps
that case finite. The full interpolation panel was unchanged.

At `99d2015` AMD passed 3,473 cases, three standalone runners,
782 examples and eight package consumers.
Intel passed all four focused source runners and examples
across the component commits. All eight final package clients
plus the implicit Euler and fixed Rosenbrock tests passed
on Intel. The six runners contain 35 cases. The same ten
clients passed generic x86-64 and AddressSanitizer on AMD
and produced AArch64 Linux objects. Arm execution remains
unverified.

## Workspace and substitution

Factor in the matrix supplied to the Jacobian callback.
Store column maxima in the invalid candidate until the first
solve. Restore the permutation to identity on each attempt.
Reuse the six stage allocations and the partial-time buffer
for backward Euler corrections. A failed stage leaves no
public estimate. Subsequent callbacks still receive freshly
poisoned output slots and must fill them all.

After partial pivoting find the furthest nonzero diagonals
of packed L and U. Start from opposite outer corners and
stop scanning a row on reaching the current band or its
first nonzero. No later row can extend either band when its
maximum possible distance fits in both. For n below eight
use full rows. This adds at most O(n²) work and O(width)
scratch. In substitution, terms outside the band are a
prefix in solve order. For a finite nonzero accumulator
their fused updates are exact identities. For either zero
replay the prefix to preserve signed zero. Thus every
remaining FMA uses the original accumulator and order.
Worst-case work and the pivot tolerance are unchanged.

Repeat all four panels after optimizing. Compare output
streams byte for byte with the initial versions. Use two
additional differential traces against `cf55009` for the
workspace change and `129cc48` for the band change. Use
s = 0 through 4095 and E313 times, signed step and initial
values at width eight. Take f = Ax with diagonal
−(1+(s+i) mod 17), and off-diagonal entries
(((31i+5)(23j+7)+37s+3) mod 59−29)/32, except A[1,0] = 600
when s is divisible by four. Accumulate in increasing j
with fused operations.

* For n = 1 + (47s mod 23), discard a trial, accept its
  replacement, advance by backward Euler with h/8, then
  accept another Rosenbrock step h. Compare all six stages
  and candidates and the Euler state. All 1,080,882 values
  agreed.
* For n = 1 + (47s mod 49), keep only s mod 6 lower and
  floor(s/6) mod 7 upper off-diagonals except the pivot
  override. Use zero outside the band with sign bit
  (i+j+s) mod 2. Zero all initial entries except i mod 5
  equal to one. Use sign bit (i+s) mod 2 for zero right-hand
  sides and partial time derivatives. All 717,220 binary64
  words for six stages and one candidate matched.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction),
`benchmarks/rosenbrock_control.mojo` and the [pinned Odeint
headers](../references.md#boostodeint-adaptive-rosenbrock-steps).
Run three pairs on CPU 3, C++ first only in pair two. Take
two warmup and seven timed batches per process and workload.
Report median ± median absolute deviation across 21 batches
in **ns per operation**. All 6,048 samples agreed on checksums
within their comparison groups.

Use n = 3, 17 or 65 with xᵢ = (1 + (37i mod 113))/16
and initial time zero. Use the autonomous E313 system
at s = 0, with upper off-diagonal 1/8 (trial). Also try
lower and upper off-diagonals 1/8 (tridiagonal) or all
off-diagonals (((31i+5)(23j+7)) mod 59−29)/128 (dense).
Use both indicated neighbors or all columns in order for
the latter callbacks. Use step 1/32 and a repeated trial
from the same state. Compare with `do_step` into separate
solution and error buffers. For setup copy x and use
`adjust_size` on a fresh Boost stepper. The workspaces
have different layouts. Exclude construction from solves.

For rejection supply h = 1/32 every time with zero retries.
For acceptance start a fresh sequence and keep h = 1/65536
across warmups and batches. Check each outcome and retain
controller history. Use both tolerances 10⁻⁸ and compare
with `try_step`. Use min(1024,1+floor(32768/n²)) iterations
per batch. Retain the solver and consume either dimension
for construction, the proposal for rejection, or component
i mod n of the solution for iteration i from zero. For
floating observations x sum Int(128x+0.172), adding six per
controlled attempt.

| Operation | AMD w1 | AMD w4 | AMD w8 | AMD Boost | Intel w1 | Intel w4 | Intel w8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Construct 65 | 267 ± 1 | 267 ± 2 | 267 ± 2 | 215 ± 8 | 237 ± 3 | 248 ± 7 | 271 ± 36 | 118 ± 5 |
| Trial 3 | 272 ± 3 | 276 ± 1 | 277 ± 1 | 246 ± 0 | 268 ± 21 | 253 ± 4 | 250 ± 0 | 298 ± 7 |
| Trial 17 | 1516 ± 4 | 1379 ± 9 | 1384 ± 2 | 3786 ± 17 | 1540 ± 7 | 1397 ± 9 | 1400 ± 5 | 4670 ± 19 |
| Trial 65 | 11870 ± 64 | 8971 ± 17 | 8692 ± 46 | 51752 ± 61 | 13871 ± 69 | 10164 ± 64 | 10125 ± 192 | 63252 ± 94 |
| Tridiagonal 65 | 16690 ± 54 | 13714 ± 38 | 13422 ± 8 | 53831 ± 126 | 17710 ± 69 | 13963 ± 86 | 13795 ± 103 | 64558 ± 78 |
| Dense 17 | 4247 ± 7 | 4143 ± 13 | 4127 ± 4 | 4858 ± 12 | 4227 ± 7 | 4059 ± 7 | 4076 ± 17 | 5559 ± 15 |
| Dense 65 | 89928 ± 141 | 87054 ± 66 | 86842 ± 40 | 70892 ± 124 | 96246 ± 536 | 92690 ± 508 | 92777 ± 1038 | 78861 ± 281 |
| Reject 65 | 12024 ± 68 | 9067 ± 15 | 8811 ± 39 | 51956 ± 203 | 13870 ± 75 | 10422 ± 48 | 10586 ± 241 | 63394 ± 120 |
| Advance 65 | 12136 ± 78 | 9171 ± 36 | 8911 ± 30 | 52016 ± 184 | 13900 ± 60 | 10594 ± 104 | 10473 ± 88 | 63382 ± 133 |

Use the saved trial for the next measurements. Evaluate
the RMS with absolute tolerance 10⁻⁵ and relative 10⁻⁴.
Take an independent snapshot or sample a prepared interval
at t = (1 + i mod 31)/1024. Allocate fresh results and
consume the norm, dimension or component i mod n as above.
Use floor(16384/n) iterations. Compare against `error` and
`calc_state`. Boost prepares dense output inside the stepper
and exposes no corresponding independent snapshot or direct
cubic derivative.

| Operation | AMD w1 | AMD w4 | AMD w8 | AMD Boost | Intel w1 | Intel w4 | Intel w8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| RMS 65 | 128 ± 0 | 80.80 ± 0.16 | 74.04 ± 0.04 | 22.69 ± 0.04 | 126 ± 0 | 166 ± 0 | 168 ± 2 | 27.03 ± 0.08 |
| Snapshot 65 | 124 ± 2 | 87.00 ± 0.24 | 82.71 ± 0.31 | — | 128 ± 1 | 81.79 ± 0.73 | 79.82 ± 1.01 | — |
| Value 65 | 69.11 ± 0.56 | 34.46 ± 0.24 | 28.14 ± 0.04 | 14.63 ± 0.40 | 61.28 ± 0.22 | 33.37 ± 0.21 | 34.06 ± 0.68 | 13.07 ± 0.14 |
| Slope 65 | 66.73 ± 0.04 | 37.72 ± 0.08 | 31.52 ± 0.12 | — | 67.88 ± 0.29 | 33.86 ± 0.82 | 34.51 ± 1.38 | — |

The structured solves benefit most. Relative to `129cc48`
the 65-component tridiagonal trial at width four fell from
23,288 to 13,714 ns on AMD and from 24,576 to 13,963 ns
on Intel. Dense n = 65 stayed within 2%. At n = 17 dense
trials slowed by 3–4%. At n = 3 a dense trial at width
four rose from 269 to 286 ns on AMD and from 240 to 270 ns
on Intel. The extra dispatch and checks can dominate small
systems. The Boost norm and interpolation kernels were
faster on these moderate inputs. Kiln's scaled reduction
is especially costly at larger widths on Intel.

## Allocations and build cost

Count `KGEN_CompilerRT_AlignedAlloc` calls with a debugger
in optimized, non-inlined wrappers around individual
operations. Use n = 65, width four and retain results.
Both machines reported these counts and requested bytes.
Construction grew by one 520-byte permutation. Compared
with `cf55009`, a repeated solve dropped from nine
allocations and 37,960 bytes to zero. Callbacks that
replace their buffers can still allocate.

| Operation | Calls | Total requested bytes |
|---|---:|---:|
| Construct | 6 | 36400 |
| First trial | 6 | 3120 |
| Repeated trial, rejected attempt, acceptance or RMS | 0 | 0 |
| Component ratios, sampled vector or slopes | 1 | 520 |
| Independent snapshot | 4 | 2080 |

An Intel heaptrack run recorded 276,938 allocations across
the full C++ process including setup and all batches.
Build costs cover complete drivers with widths 1, 4, 8
and 16 in Mojo.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 3.34 | 402196 | 263817 | 11776 |
| AMD Boost | 1.85 | 384924 | 105030 | 11776 |
| Intel Kiln | 6.22 | 426504 | 266926 | 19552 |
| Intel Boost | 3.87 | 577344 | 96894 | 13568 |
