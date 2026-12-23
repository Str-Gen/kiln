# Parameterized linear congruential engine

E017 establishes the integer RandomWordEngine trait with mutable next_word
and inclusive compile-time min/max. It borrows no global RNG state; caller
owns seed/state and chooses suitable statistical parameters. Implement
`LinearCongruentialEngine[a,c,m]` with UInt64 state and exact affine recurrence.
Modulus zero denotes wrapping modulo 2^64; nonzero m>1 and a,c<m. For c=0
require multiplier coprime to modulus (odd when m=0) to retain nonzero range;
reduce seed modulo m, remap zero to one for multiplicative engines. This
matches Boost seed behavior on the supported parameter domain. State copies
are independent. `next_word` O(1) word operations, using UInt128 product and
addition for nonzero modulus, wrapping scalar for zero modulus. `discard`
composes affine maps by binary exponentiation, O(log(count+1)) and O(1)
scratch. Zero count no-op. No runtime allocation, no cryptographic claim.
Tests Boost known minstd prefix, exhaustive small seeds, copy/skip consistency,
full wrap recurrence, wide-modulus independent repeated-doubling model, huge
skip composition and custom engine trait. Pinned stdlib Philox Random has
separate recurrence; no equal-stream overlap. Boost.Random LCG differential
comparison at exact module revision on supported matching coefficient ranges.

Reference: [Boost.Random linear_congruential.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/linear_congruential.hpp), module revision `edf1d832230b608ab633d9e0756469a309430b68`, Boost Software License 1.0, superproject `0a88d6c4156283adb7e9333321bae8c9824a443c`.
Compare modes (a,c,m): (48271,0,2147483647), (3,5,31),
(6364136223846793005,1442695040888963407,0), and the same latter
coefficients with modulus 18446744073709551557. Seeds 0,1,20261223 and
UInt64.max. Emit 128 consecutive words, copy and advance 256 steps,
emit 64 copied words and 64 words from the untouched original. Mac
arm64 exact trace match, 4096 records with SHA256
`89f5e3f4505f431c50794e9b35702233688f9d6ebf748c5f0ad2746405e18027`.
Three rejected parameter fixtures and packaged consumer passed.
AMD verification pending.

`benchmarks/lcg.mojo` uses seed 20261223, 65536 sequential draws per sample,
wrapping sum consumed, construction excluded, two warmups and seven samples,
one thread, eight bytes of engine state. Apple M2 Pro, Mojo 1.3.0 `-O3
--fp-mode contract=off`, Apple clang 21 C++17 `-O3 -DNDEBUG
-ffp-contract=off`. All 28 mode/sample checksums matched across runs.
An experimental specialization for m <= 2^32 uses a UInt64 intermediate
because (m-1)^2+(m-1) < 2^64. Initial scalar medians in mode order were
5.37, 5.78, 2.21, 12.66 ns; the specialization measured 11.02, 9.11,
2.21, 11.09 ns. Final scalar repeat 9.02, 8.03, 1.88, 10.97 ns;
matched Boost 8.62, 5.91, 1.31, 17.65 ns. Shared-load variation is
substantial, so retain scalar implementation and width boundary test.
Raw measurements and alternative source are retained in ignored evidence.
Cross-architecture performance remains pending.
