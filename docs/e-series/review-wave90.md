# E357–E360 · Wide products

[API and proofs](../wide-products.md) · [Reference procedure](../references.md#boostint128-wide-products) · [Mojo driver](../../benchmarks/wide_products.mojo)

## Evidence

The first full run caught a stale import in the
older midpoint test after sharing its BigInt model.
At `3410e8e` AMD passed the complete locked wave
including formatting, package build, 3,663 reported
cases, three standalone runners, 827 examples and
eight package clients. This snapshot includes E361.
Intel passed the focused source checks and all
ten package clients including the midpoint test and
example. The eight new clients also passed generic
x86-64 and AddressSanitizer runs and compiled to
AArch64 Linux objects at `700b3da`. Arm execution
remains unverified.

Both sums matched the external integer models on
131,072 triples each. The signed panel included
4,203 representable results after an overwide
product. The two division panels matched 720,896
quotient, residual and error decisions across all
eleven rounding rules, including a replay after
the code layout change at `a0b95bc`. Native tests
include every normalization distance, estimates
needing two corrections, final quotient overflow,
mixed-sign cancellation and errors in each lane
of widths up to 16.

## Reproduction

Use the [wave 59 configuration](review-wave59.md#reproduction),
CPU 3, three process pairs, reverse the second order
and take seven batches after two warmups per
process. On both hosts use the native driver at
`a0b95bc`. All 2,100 measurements agreed on
corresponding checksums. Medians ± MAD below
are nanoseconds per pass of 17 or 4,099 triples.

Reset the E357 stream per workload. For the three
sum workloads skip one leading triple. Keep every
answer and sum the low 16 bits. Use max(2,32768
div n) passes per batch. For ordinary signed and
unsigned sums compare sequential Boost.Int128
`ckd_mul` and `ckd_add`. The driver restricts x,
y and z to 62, 64 and 126 bits here, alternating
the sign of x on signed data, so all products
fit. For cancellation set bit 126 on the first
word shifted right two, multiply by two and subtract the
first operand. Use Boost.Multiprecision fixed
`int256_t` arithmetic with a final range check.

| Sum | AMD w1 | AMD w8 | AMD Boost | Intel w1 | Intel w8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|
| Signed 17 | 40.55 ± 0.04 | 49.33 ± 0.09 | 135 ± 0 | 63.91 ± 13.71 | 59.96 ± 10.25 | 110 ± 28 |
| Signed 4099 | 9683 ± 7 | 12009 ± 9 | 33127 ± 21 | 9965 ± 19 | 12669 ± 178 | 22510 ± 134 |
| Unsigned 4099 | 6056 ± 6 | 7622 ± 2 | 23411 ± 26 | 6883 ± 10 | 8356 ± 30 | 18039 ± 24 |
| Cancellation 4099 | 9679 ± 6 | 12011 ± 6 | 246017 ± 152 | 9974 ± 17 | 12693 ± 169 | 276108 ± 583 |

For product division use max(2,8192 div n) passes.
Keep the quotient and residual and sum the low
16 bits of their XOR. The Boost adapter multiplies
magnitudes in fixed `uint256_t`, calls `divide_qr`,
compares residual distances, applies nearest-even
rounding, checks range and restores signs.
Use the driver's short products (62-bit factors),
64-bit divisor, power 2^80, full unsigned and
mixed-sign workloads. All divisors are positive.

| Division | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Full 17 | 296 ± 0 | 1013 ± 6 | 285 ± 1 | 1013 ± 3 |
| Short 4099 | 22569 ± 10 | 104773 ± 210 | 22234 ± 39 | 101450 ± 236 |
| 64-bit 4099 | 35904 ± 46 | 124653 ± 155 | 33264 ± 430 | 124719 ± 534 |
| Power 4099 | 24357 ± 10 | 224064 ± 360 | 22638 ± 386 | 236518 ± 1010 |
| Full 4099 | 70832 ± 25 | 289002 ± 1172 | 69016 ± 341 | 289061 ± 1795 |
| Signed 4099 | 81918 ± 90 | 302211 ± 891 | 96931 ± 205 | 313422 ± 2566 |

At `f9c0282` bitwise division took 1,828 µs
on AMD and 4,555 µs on Intel for 4,099 full
products. Normalized division brought those
medians down to 83 and 82 µs by `3410e8e`, but
short products rose from 23 µs on both CPUs
to 29 and 34 µs. A guard for two small operands
increased AMD short time to 36 µs. Separating
the normalized routine from the inlined word
case restored the short workload and improved
the full case on both hosts. Signed w8 sums
also fell from 42 and 71 µs to 12 and 13 µs by
checking sign extension jointly. Scalar sums
remain faster for the 4,099-triple passes on both hosts.

## Cost

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 1.66 | 376408 | 62212 | 11776 |
| AMD Boost | 1.72 | 366680 | 88440 | 11776 |
| Intel Kiln | 2.43 | 387800 | 62925 | 19220 |
| Intel Boost | 4.44 | 420356 | 109004 | 13564 |

The fixed products and quotients require no heap
scratch. Breakpoints on the Mojo runtime aligned
allocator showed no allocations on either CPU
for a signed and unsigned w8 sum and a pair of
full divisions at `700b3da`. Intel heaptrack
saw 482 calls across the entire Boost driver,
including setup and reporting.
