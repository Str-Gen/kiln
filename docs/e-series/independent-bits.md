# Unbiased independent bit packing

IndependentBitsEngine[E,bits] takes owned RandomWordEngine with min<max,
1<=bits<=64. Uniformity conditional on independent uniform source words;
normalize by subtracting min, rejection uses exact range cardinality 1..2^64
in UInt128. Match Boost's balanced chunks. m=floor(log2(cardinality)),
n=ceil(bits/m), w0=bits/n, n0=n-bits%n. Compute largest multiple y0 of
2^w0 no greater than cardinality, increment n once if rejected-count > y0/n,
recompute w0/n0. For each of n0 w0-bit chunks then remaining w0+1-bit chunks,
reject normalized u>=floor(cardinality/2^chunk)*2^chunk, concatenate low
bits in order. Special case width64 shift, mask helper. Accepted chunks are
exact uniform; independent chunks form uniform output. Acceptance per draw
at least 1/2, expected <=2n draws per output and no finite worst case under
arbitrary input streams. Fixed scratch. Independent copies. Test scripted
rejected sequences, exhaustive equal-mass small cases, full word, nonzero
min, power/nonpower ranges, trait nesting. Boost matching trace with same
word type and source. If Boost arithmetic special cases fail full word,
record matched domain and retain independent native exact test.

Expose `random_bits[bits](mut source)` for borrowed engine state, shared by
adapter and downstream samplers. It uses the same chunk policy and changes
only caller's source state; tests compare draw counts with owned adapter.

Reference: [Boost.Random independent_bits.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/independent_bits.hpp), revision and license as recorded in [E017](lcg.md).
Compare Boost's owned independent_bits_engine from const base reference with
MT19937 width64, LCG (48271,0,2147483647) width53, LCG (3,5,31) width7,
wrapping LCG (6364136223846793005,1442695040888963407,0) width64. Seeds
0,1,331,UInt32.max; emit 2048 draws, copy and advance 625 steps, then 128
copied draws and 128 original draws. Mac exact 36864-record match, SHA256
`a1a9daa005dbd7cb219a73f11ffec87b28815929ce0c972bd6773c1000c75f51`.
Custom six-symbol source verifies exact rejected draws and nonzero min;
exhaustive 24 accepted pairs produce exactly three of each 3-bit result.
Full-width and nested adapters, copy/skip, three rejected compile-time
configurations and packaged consumer passed.

The initial implementation uses a widened cardinality comparison. If
accepted==cardinality, all source words meet the acceptance condition and
one direct draw suffices. Otherwise accepted<2^64, so the hot rejection
comparison fits UInt64. The compile-time selection preserves all accepted
words, order and draw counts. Native baseline/optimized traces and all 28
benchmark checksums agree. `benchmarks/independent_bits.mojo` uses seed
20261223, 65536 returned words per sample, consumed wrapping checksum,
construction excluded, one thread, two warmups and seven samples. Engine
storage is base state; constant scratch. Same M2 Pro compiler and flags as
E017. Native baseline median 7.10,19.91,23.44,1.62 ns, optimized
8.09,16.82,20.75,1.34 ns, matched Boost 7.13,12.13,26.31,1.88 ns in stated
configuration order. Shared load varied; these are preliminary measurements.
Raw panels and baseline source retained. AMD verification pending.
