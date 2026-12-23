# Integer lagged Fibonacci engine

E019 adds `LaggedFibonacciEngine[bits,long_lag,short_lag]`, 1<=bits<=64,
0<short_lag<long_lag, UInt64 word output in [0,2^bits-1]. Seed from the
Boost-matching minstd_rand0 affine recurrence a=16807,c=0,m=2147483647 with
UInt32 seed (default 331), pack one or two consecutive 32-bit words little
word first and mask to width. Share this seed-packing helper with the next
subtract-with-carry engine. Store one ring of long_lag words and a cursor.
For oldest slot k, the shorter-lag term is k+long-short wrapped; add the
terms modulo 2^bits and replace oldest slot; advance modulo long_lag. This
is equivalent to Boost's sequential block refill but performs O(1) worst
case next_word operations, O(long_lag) seed/copy and O(count) discard.
Fixed state storage, independent copies, explicit seeding and no global state.
Tests independent growing sequence model, seed packing, boundaries, copy and
skip, widths 8/32/48/64 with several lag pairs. Boost integer lagged_fibonacci
engine scalar seeds and exact traces, no Philox overlap. Invalid lags/width
rejected separately at compile time. Noncryptographic generator.

Reference: [Boost.Random lagged_fibonacci.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/lagged_fibonacci.hpp)
and `detail/seed_impl.hpp`, revision and license as recorded in [E017](lcg.md).
Compare unsigned 64-bit Boost `lagged_fibonacci_engine` with configurations
(bits,p,q) of (8,7,3), (32,17,5), (48,607,273), (64,5,4), seeds
0,1,331,UInt32.max. Emit 2048 draws, then copy and advance 625 steps,
emit 128 copied words and 128 from the original. Mac exact match in all
36864 records, SHA256
`48715fc6da1421517f45ad2c0961971e51149cfcf24e70358f26a2d5317265d5`.
Three rejected compile-time shapes and packaged consumer passed. Group the
wrapped index as cursor+(p-q) so the intermediate remains below p.

`benchmarks/lagged_fibonacci.mojo` uses seed 20261223, 65536 sequential draws
per sample, consumed wrapping checksum, construction excluded, one thread,
two warmups and seven samples. Engine storage p UInt64 words and cursor.
Same Mac M2 Pro compiler and flags as E017. All 28 checksums match. Final
Mac medians (configuration order above) native 12.51, 9.84, 2.04, 9.00 ns;
Boost 1.78, 1.64, 1.50, 1.37 ns. Native first panel 7.66, 11.70, 2.76,
10.41 ns, substantial shared-load variation. The constant worst-case ring
step meets the stated algorithmic bound; scalar measurements do not support
a speed advantage. Raw panels retained in ignored evidence. AMD and
cross-architecture verification remain pending.
