# E245–E248 · Exact counting

[Contracts and proofs](../exact-counting.md) · [Integer and Boost.Math checks](../references.md#boostmath-exact-counting) · [Driver](../../benchmarks/exact_counting.mojo)

The four test runners cover 21 cases, including exact budget boundaries,
wide indices, negative starting values and prime valuations. They
and the four examples passed from source and package on both Linux
x86-64 hosts. The frozen AMD run at `e551b82` passed 3,103 cases,
three standalone runners, 714 examples and eight package clients.
All eight generic x86-64 and AddressSanitizer clients also passed
on AMD. Eight AArch64 Linux objects compiled. Arm execution remains unverified.

## Four-wave review

The last sixteen contracts share sparse normalization, exact ratio
rounding, error reporting by input index, vector tail handling,
elliptic mean updates and word arithmetic. The factorial tree
dispatches statically on machine or arbitrary-precision factors.
Its signed cases use the same nonnegative kernel. Word carries and
exact divisions depend on earlier words. They stay scalar. Returning
owned integers keeps the bit cap local to each operation. The
Fibonacci pair avoids recomputing the shared prefix.

This review replaced two small calls to the pinned library with
direct UInt64 recurrences, so the pinned comparisons exercise
independent implementations even for small inputs. Packing factors
also reduces passes over long binomial coefficients. For the other
waves, SIMD remains optional where crossover depends on data or CPU.
Across these four distinct native benchmark programs, optimized
builds took 1.72–2.14 s on AMD and 2.26–3.73 s on Intel. The largest
driver text size was 114,093 bytes for floating-point steps on Intel. The
measurements include different sets of specializations and are
single build observations.

## Reproduction

Use the [wave 59 hosts, compilers, flags and CPU affinity](review-wave59.md#reproduction)
with `benchmarks/exact_counting.mojo` and the Boost versions linked
above. Run one process at a time, three per driver. Use two warmups
and seven timed samples per process. Construct and dispose of the
owned integer results during timing. Keep every result and consume
its signed bit length, adding both lengths for pairs. Inputs are
deterministic. Checksums agreed across all 5,334 timed samples.

* For n in {7,20,33,127,513,2049,4097} use k = ⌊n/2⌋. Time n!,
  n!!, the falling product at n and rising product at −n of
  order k, and C(n,k). Repeat max(1,⌊4096/n⌋) times per sample.
  Also time C(n,5) with 1,024 repetitions. Preflight by splitting
  n! using parity, falling products and binomial coefficients.
* The sequential Mojo baseline multiplies a BigInt by BigInt(i)
  for i = 2,…,n. The Boost adapter multiplies a `cpp_int` in
  place by machine factors and applies exact successive divisions
  for binomials. This is a model using Boost integer arithmetic.
  The floating Boost.Math factorial functions have a different
  precision contract. Where in range, also measure pinned
  `factorial`, `perm` and `comb`, converting to BigInt and applying
  the sign for the reflected rising product.
* For n in {33,93,257,4097,16385,65537} repeat max(1,⌊65536/n⌋)
  times. Use Boost.Math `fibonacci<cpp_int>` or construct its
  generator, call `set(n)` and retrieve the first two outputs.
  Check the native pair against both single-index calls.

## Measurements

Median nanoseconds per result at n = 4,097, with median absolute
deviation in parentheses.

| Operation | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Factorial | 197,708 (271) | 596,560 (840) | 194,141 (633) | 551,618 (283) |
| Double factorial | 67,972 (160) | 147,963 (99) | 66,525 (817) | 136,971 (163) |
| Falling | 73,220 (180) | 180,823 (160) | 70,831 (409) | 182,229 (226) |
| Rising | 73,151 (121) | 175,165 (241) | 70,911 (1,045) | 164,166 (240) |
| Central binomial | 332,862 (732) | 449,298 (821) | 490,459 (148) | 456,634 (788) |
| Choose five | 44.5 (0.2) | 36.7 (0.7) | 57.3 (4.9) | 42.1 (0.9) |
| Fibonacci | 2,416 (15) | 1,523 (4) | 2,164 (10) | 1,411 (19) |
| Consecutive pair | 3,042 (35) | 3,103 (9) | 2,708 (11) | 2,852 (10) |

The sequential Mojo factorial used 1,683,021 (5,127) ns on AMD
and 1,795,719 (3,723) ns on Intel. Before packing word factors
(commit `8016ccd`) the central binomial medians were 693,627
(6,590) and 975,855 (506) ns. Packing helped on both CPUs. The
Intel result remains slower than the Boost model at this size.
At n = 65,537 single-index Fibonacci took 255 and 256 µs, versus
109 and 97 µs with Boost. Large products remain a cost in Kiln's
schoolbook arithmetic.

At n = 20 factorial took 30.9 (0.6) and 29.9 (0.4) ns on AMD
and Intel, versus 27.3 (0.6) and 25.3 (0.7) ns for the pinned
stdlib. The corresponding central binomials took 35.4 (0.5) and
41.3 (0.5) ns, versus 82.9 (0.3) and 79.3 (2.0) ns.

The Mojo driver took 1.74 and 2.71 s to build, with 64,886 and
65,647 text bytes. Peak timed process RSS was 11,776 and 19,340 KiB.
In a separate Intel GDB run, counting `KGEN_CompilerRT_AlignedAlloc`
calls attributed to each operation, n = 127 factorial used 44
buffers (592 total requested bytes), double factorial 22 (248),
each signed product 23 (276) and central binomial 4 (60).
At n = 4,097 Fibonacci used 61 buffers (6,212 bytes) and the pair
68 (8,040 bytes). These totals include temporaries and exclude
activity outside the Mojo list allocator.
