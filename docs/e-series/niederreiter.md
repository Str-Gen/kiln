# Niederreiter base-two sequence

Implement digital net with independently generated irreducible polynomials
in ascending binary encoding and direction matrix via formal series
recurrences over GF(2). Start from zero-skipping Gray-coded point sequence
with fixed dimension/word width, seek/restart/exhaustion policy shared with
Sobol if useful; direction generator distinct. Match Boost's polynomial
order and initial direction construction on supported small dimensions; no
upstream table copying. Test known small prefixes, direct matrix multiplication
model, boundary bit widths, seek, independent copies, custom dimension
specialization. Complexity O(d) point steps, O(d*w) direction storage,
explicit polynomial construction bound; compare exact integer outputs.

Native `NiederreiterSequence[dimension,bits=64]` supports dimensions 1–64 and
bits 1–64. Generate irreducible GF(2) polynomials in ascending binary
encoding, including x and x+1, by trial polynomial division through all
monic divisors of degree <= half the candidate degree. Odd divisors suffice
for odd candidate; even candidate with degree >1 is reducible by x.
The first 64 irreducibles have degree <=8, so candidate search is bounded
by 2^9, divisors by 2^5 and each remainder needs at most 9 XOR/shift steps.
Direction construction follows Bratley, Fox, Niederreiter, *ACM Transactions
on Modeling and Computer Simulation* 2 (1992), p.195ff: powers of the
irreducible polynomial and unrestricted V coefficients, with later
coefficients obtained by the binary recurrence. Compute parity using
popcount on two UInt64 halves of a UInt128 polynomial. All needed
exponents fit below 72. O(d*w²) construction word operations after the
bounded polynomial search, O(d*w) stored words and O(w) temporary direction
scratch, plus temporary matrix during construction. The shared digital net
engine from E026 yields O(d) point steps and O(d*w) seek; zero initial point
skipped, integer scale 2^bits, owned snapshots and independent copies.
No pinned stdlib counterpart.

Reference: [Boost.Random niederreiter_base2.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/niederreiter_base2.hpp),
`detail/niederreiter_base2_table.hpp`, `detail/gray_coded_qrng.hpp`, pinned
revision/license as recorded in [E017](lcg.md). Pinned Boost.DynamicBitset
header dependency revision `6e5931fef13f0da404c5066918ce89e4736b8842`, Boost
Software License 1.0; native generates polynomial and direction data without
copying the Boost tables. Compare (dimension,width) = (1,16), (2,32),
(4,64), (64,64), seek after indexes 0,17,1024,65500, emit all coordinates of
next 32 points. Mac exact 9088-record match SHA256
`c713c8afba804538d6e1a8af28a52451272a9b1251c0c918807b9f6a4f69b686`.
Known 2D prefix, direct Gray-code multiplication model, initial high-dimension
coordinates, independent seek/sequence equivalence, full-width and width1
exhaustion, rejected dimension and packaged consumer passed. Both Sobol and
Niederreiter native tests rerun for layout experiments.

`benchmarks/niederreiter.mojo` seeks after index17, consumes all coordinates
for 32768 points per sample, wrapping checksum, construction/seek excluded,
one thread, two warmups and seven samples. Dimensions 1/2/4/8/16/32/64 with
widths 16/32/64/64/64/64/64. Same M2 Pro compiler and flags as E017.
All 49 benchmark checksums and trace matched both storage layouts. Row-major
baseline medians 7.81,3.11,8.30,12.42,25.79,37.35,58.35 ns per point;
matched Boost 1.97,2.40,2.89,8.89,16.54,27.57,44.11 ns. Column-contiguous
experiment 7.54,2.81,8.58,12.70,26.18,37.93,55.27 ns, matched Boost repeat
2.80,5.11,7.51,9.11,21.63,40.52,59.90 ns. No consistent material benefit
under varying load, retain original layout without extra specialization.
Alternative source and raw panels retained. AMD verification pending.
