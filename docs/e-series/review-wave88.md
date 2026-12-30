# E349–E352 · Hyperbolic intervals and arctangent

[Contracts and proofs](../interval-hyperbolic.md) · [Boost checks](../references.md#boostinterval-hyperbolic-functions-and-arctangent) · [Mojo driver](../../benchmarks/interval_hyperbolic.mojo)

## Evidence

At `c0fc1e2` AMD passed the complete locked wave
with formatting, package build, 3,632 reported
cases, three standalone runners, 818 examples and
eight new package consumers. Intel passed the source
checks and the final package tests with 13 cases and
four examples. All eight clients passed AMD generic
x86-64 and AddressSanitizer runs and compiled to
AArch64 Linux objects. Arm execution is unverified.

All 196,664 enclosure pairs matched the independent
Boost.Multiprecision and analytic brackets. This
panel complements the integer error proofs. It
does not establish that the computed enclosures
are always the narrowest possible. Native tests
include rational Taylor and alternating sums,
square bounds on the octant pivot, all 1,024
nonnegative powers-of-two exponents and comparisons
with the four stdlib point functions.

| Function | Pairs | Kiln outside | Kiln wider | Boost.Interval policy misses |
|---|---:|---:|---:|---:|
| sinh | 49,166 | 0 | 0 | 23,106 |
| cosh | 49,166 | 0 | 0 | 4,301 |
| tanh | 49,166 | 0 | 0 | 27,115 |
| atan | 49,166 | 0 | 0 | 47,109 |

The policy relies on the system math library
honoring directed rounding. These counts apply
to the tested policy, build and machine. A miss
means the result failed to contain the reference
bracket, including cases with reversed endpoints.
Use only endpoint-matched inputs for timing against
Boost. In particular, of 25,601 arctangent grid
points only zero matched. The interval sweep gave
1,033 matching arctangent ranges of length ⅛.

## Reproduction

Use the [wave 59 configuration](review-wave59.md#reproduction),
with `-frounding-math -fno-fast-math` also on the
C++ build. Pin to CPU 3 on idle machines. Run
three process pairs, reverse the second order
and take seven batches after two warmups per
process. Each batch cycles through preconstructed
intervals for 8,192 calls. Retain each result,
mix the endpoint bits as in the driver and sum.
The two implementations agreed on every shared
checksum in 672 total measurements.

* First probe each host with the linked policy
  and final timing flags. Compare all four grids
  and the two arctangent interval sweeps, 110,598
  inputs per host. Use the driver's eight integers
  k for each function. For hyperbolic functions
  take singleton k/16. For arctangent use
  [k/32,k/32+⅛]. All selected pairs agree with
  both host probes and the independent bracket.
* For native-only series take 4,096 steps of
  the E345 recurrence from 20261230. Let x be
  the high word divided by 2^22 minus 512. Test
  sinh and cosh on [x,x+⅛], tanh and atan on
  [x/32,x/32+⅛], and small points x/1024.
  The wide point series masks the word with
  `0x7FEFFFFFFFFFFFFF` and reinterprets the bits.

Median ns per call ± median absolute deviation
follow. Use caution with Intel frequency variation,
particularly for the small matched sinh set.

| Work | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| sinh | 92.46 ± 0.14 | 31.11 ± 0.02 | 161 ± 40 | 32.03 ± 1.57 |
| cosh | 90.14 ± 0.11 | 74.92 ± 2.32 | 119 ± 1 | 32.53 ± 1.91 |
| tanh | 105 ± 0 | 31.45 ± 0.01 | 145 ± 1 | 32.35 ± 1.03 |
| atan | 160 ± 0 | 86.48 ± 0.17 | 227 ± 1 | 45.81 ± 0.04 |
| sinh spans | 183 ± 0 | — | 248 ± 2 | — |
| cosh spans | 179 ± 0 | — | 249 ± 1 | — |
| tanh spans | 209 ± 0 | — | 291 ± 1 | — |
| atan spans | 176 ± 0 | — | 251 ± 2 | — |
| atan small | 86.47 ± 0.03 | — | 122 ± 0 | — |
| atan bits | 8.15 ± 0.01 | — | 10.66 ± 0.09 | — |

Boost was faster on the shared selected sets.
Compared with `a3d43da`, reducing around π/8
shortened both arctangent polynomial chains from
28 to 13 terms. The native span median fell from
294 to 176 ns on AMD and 397 to 251 ns on Intel.
Replay 65,536 recurrence steps using x as above,
the wide point b and c = (i+1)/32768 for zero-based
i. Check sinh on [x,x+⅛], cosh on [−b,b], tanh
on [x/32,x/32+⅛] and atan on [x/64,x/64+⅛],
[c,successor(c)], b, 1/c and x/1024. All 524,288
endpoint pairs stayed bitwise identical. The older
exp and log panels also remained unchanged.

## Cost

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 1.39 | 378484 | 45564 | 11776 |
| AMD Boost | 0.34 | 119520 | 17621 | 11776 |
| Intel Kiln | 1.84 | 403992 | 46235 | 17268 |
| Intel Boost | 0.38 | 153288 | 11862 | 13564 |

These are complete drivers. Separate aligned-allocation
breakpoints on both hosts saw no calls while evaluating
ordinary, tiny, extreme and unbounded inputs. Tables
are compile-time constants. Intel heaptrack saw 18
allocations for the full C++ process including setup.
Raw data are under `profiling/blue1/dec29/{w88p,b88*,p35[0-2],p349,regression88*,match88*,arch88*,alloc88p*}`.
