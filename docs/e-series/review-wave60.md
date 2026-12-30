# E237–E240 · Binary64 steps and diagnostics

[API, errors and proofs](../float-steps.md) · [Boost.Math panels](../references.md#boostmath-binary64-steps) · [Driver](../../benchmarks/float_steps.mojo)

## Coverage

Tests compare against pinned `nextafter`, `ulp`, `isclose` on its
shared domain and independent powers of two. They include both sides
of every normal binade, subnormals, signed zeros and the greatest
finite values. Wide steps cover Int128 extrema and exact counts
through twice the largest positive rank. Error checks include
precedence in offset spans and tails. A further 65,536 randomized
groups agree with scalar movement at widths 1, 2, 4 and 8. Five
compile probes reject width 16.

All four test clients (18 cases) and four examples ran on both Linux
x86-64 hosts. AMD also ran the generic x86-64 and AddressSanitizer
builds. All eight compiled to AArch64 Linux objects. Execution on Arm
is unverified. The external panels document boundary exceptions,
rounded distances and the treatment of relative overflow separately.

## Reproduction

Use the [wave 59 hosts, compilers and flags](review-wave59.md#reproduction),
substituting `benchmarks/float_steps.mojo` and the linked Boost.Math
headers. Prepare each input outside timing. Reset the distance panel
generator to 20261230 for each n = 7, 33, 257, 4,099 and 65,537.
Keep each word's sign and fraction. Use biased exponent 959 + i mod
128 for index i from zero. The second input advances the first by
1 + i mod 31 steps. Offset both spans by one element.

Test common jumps of 1 and 1,000,003, signed distance, spacing and
both error measures. The C++ adapter fills fresh vectors with Boost
results. Convert the small exact distances to signed 128-bit lanes.
The native stdlib loops use `nextafter` toward infinity and `ulp`.
Include output allocation, initialization and disposal. Keep each
result live and check a mix of the endpoint bits, or the sum of the
endpoint distances. The driver also preflights every native element.
All 6,720 timed batches agreed on checksums.

## Measurements

Median nanoseconds per batch operation on 4,099 elements, with median
absolute deviation in parentheses. Each of three processes performs
two warmup and seven timed samples of max(1, ⌊65536/n⌋) operations.
Pin to CPU 3 on each idle host. Time one process at a time.

| Host and operation | Width 1 | Width 4 | Width 8 | Boost | Mojo stdlib |
|---|---:|---:|---:|---:|---:|
| AMD one step | 4,475 (6.7) | 1,070 (2.1) | 766 (1.4) | 36,279 (44.1) | 4,087 (6.0) |
| AMD large jump | 4,473 (3.3) | 1,070 (2.0) | 768 (5.3) | 54,397 (140.1) |  |
| AMD distance | 3,235 (12.7) | 3,194 (15.4) | 3,549 (26.1) | 28,027 (154.9) |  |
| AMD spacing | 2,877 (4.0) | 929 (4.7) | 567 (15.3) | 14,694 (15.4) | 12,743 (27.3) |
| AMD relative | 7,439 (8.7) | 2,327 (6.0) | 1,367 (5.4) | 6,284 (5.9) |  |
| AMD epsilon | 7,625 (9.3) | 2,471 (2.0) | 1,432 (1.3) | 6,277 (3.3) |  |
| Intel one step | 3,918 (8.9) | 1,511 (42.3) | 1,401 (6.9) | 31,526 (353.5) | 5,235 (24.3) |
| Intel large jump | 3,919 (8.2) | 1,399 (5.1) | 1,404 (10.1) | 56,239 (760.5) |  |
| Intel distance | 3,338 (40.8) | 4,031 (16.2) | 4,779 (145.7) | 27,701 (705.1) |  |
| Intel spacing | 2,469 (20.6) | 1,196 (12.1) | 1,168 (14.7) | 10,460 (7.9) | 4,304 (49.9) |
| Intel relative | 5,892 (75.5) | 2,234 (18.3) | 2,319 (84.4) | 6,206 (5.3) |  |
| Intel epsilon | 6,003 (19.5) | 2,313 (5.2) | 2,341 (40.2) | 6,588 (3.3) |  |

Computing the common legal interval once reduced the width-four
large-jump median from 6,004 (9) to 1,070 (2) ns on AMD and from
5,528 (44) to 1,399 (5) ns on Intel. The earlier implementation
at `baacb11` checked each lane in Int128 using the same methodology.
Width eight also helped spacing on AMD. Distance still widens every
lane, with a penalty at width eight on both hosts. At n = 7 the
Intel large-jump medians were 21.0 (1.3) ns for width one and
54.2 (1.9) ns for width eight. Keep the portable width-one default
and select wider blocks for measured workloads.

The whole Mojo driver compiled in 1.92 s on AMD and 3.05 s on Intel,
with 110,212 and 114,093 text bytes. These are single observations.
Peak native process RSS across timed runs reached 19,456 and 29,976
KiB respectively.

An Intel GDB probe at n = 17 set a breakpoint on
`KGEN_CompilerRT_AlignedAlloc` and called both advance overloads
and the other four batch functions once per width. After preparing
two value lists and one list of shifts, it recorded 20 allocations
of 136 bytes and four of 272 bytes. That accounts for exactly the
Float64 and Int128 outputs. The probe counts list allocator requests,
excluding other runtime activity.
