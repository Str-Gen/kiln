# Shifted XOR word composition

XorCombineEngine[E1,E2,s1,s2] owns each base independently; shifts 0..63,
apply ordinary wrapping UInt64 left shift then XOR. One draw from each per
output, O(1) extra operations, fixed scratch, independent copies, discard
loops. Bounds must cover shifted results; conservative [0,mask] with mask
bitwise union of shifted all-ones through bit length of each base max,
especially width64. Boost reports unshifted max/min despite applying shifts;
compare emitted streams, document bound difference. No claim independent
uniform result in arbitrary configurations; RandomWordEngine only indicates
range, sampler use requires uniformity. Test custom counting and real LCG,
zero and extreme shifts, equal-source cancellation, copy/skip and bound.

Reference: [Boost.Random xor_combine.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/xor_combine.hpp), revision and license as recorded in [E017](lcg.md).
Compare unsigned 64-bit wrapping LCG A (6364136223846793005,
1442695040888963407,0) and multiplicative LCG B (48271,0,2147483647).
Configurations (first,second,shift1,shift2): (A,A,0,0), (A,B,63,1),
(B,B,3,7), (B,A,31,32). Initialize first with seed 0,1,331,UInt32.max
and second with seed+1 in UInt64. Pass explicit const base references to
Boost to select its copy constructor; the same-type mutable argument
pair otherwise selects its iterator constructor. Emit 2048 draws, then
copy and advance 625 steps, emit 128 copied words and 128 from the original.
Mac exact 36864-record match, SHA256
`3f80fe10e2dfbf8a07ac57293e20f496f6ba9bbc036ad576f6481e94f5083ed2`.
Boost min/max are based on unshifted sources and can exclude actual outputs;
native min/max are conservative shifted word masks. Compare emitted words,
with native bounds verified independently. Tests cover same-stream
cancellation, exact base advancement and shifts 0 and 63, independent
copy/skip, rejected shift64 and packaged consumer.

`benchmarks/xor_combine.mojo` uses seeds 20261223 and 20261224, 65536
returned words per sample, consumed wrapping checksum, construction
excluded, one thread, two warmups and seven samples. Engine storage two
base states and constant scratch. Same M2 Pro compiler and flags as E017.
All 28 checksums matched; Mac scalar medians 1.71,6.71,6.21,5.65 ns,
Boost 1.24,5.86,11.11,7.83 ns in stated configuration order. Native
composition is already two base calls, shifts and XOR; retain scalar
implementation. Raw panels retained. AMD verification pending.
