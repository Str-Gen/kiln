# Subtract-with-carry engine

E020 adds `SubtractWithCarryEngine[bits,long_lag,short_lag]`, 1<=bits<=64,
0<short_lag<long_lag, following the Boost integer recurrence. Seed with the
LCG a=40014,c=0,m=2147483563, UInt32 scalar seed default19780503, seed0 maps
to default, pack consecutive 32-bit words little word first and mask.
Initialize carry to one iff the last state word is zero. Ring cursor selects
oldest word a and short-lag word b. Compute `(b-a-carry) mod 2^bits` with
unsigned wrapping and low mask; next carry is one iff b<a or b==a and prior
carry is one. This avoids overflow in the borrow comparison for width64.
Replace oldest slot, advance cursor. O(1) worst-case draw, O(long_lag)
seed/copy, O(count) discard, fixed owned state and independent copies.
Test model with widened signed subtraction/borrow, seed0 default, width64
edge cases, known ranlux base sizes (24,24,10 and 48,12,5 as matched), and
invalid compile-time shapes. Boost comparisons only for widths with
representable internal modulus, explicit width64 native model. No global
state or cryptographic claim.

Reference: [Boost.Random subtract_with_carry.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/subtract_with_carry.hpp), revision and license as recorded in [E017](lcg.md).
Compare unsigned 64-bit Boost `subtract_with_carry_engine` (its parameter
order is bits,short,long) using native (bits,long,short) configurations
(1,3,1), (24,24,10), (48,12,5), (63,7,3), seeds 0,1,19780503,UInt32.max.
Emit 2048 draws, then copy and advance 625 steps, emit 128 copied words
and 128 original words. Mac exact match in 36864 records, SHA256
`5231cfe55f32019acf5603a0ddc25be1210c29a3675e8884f24f3458337fea14`.
Boost's modulus expression cannot represent 2^64 in its UInt64 type;
width64 native contract uses the signed 128-bit independent growing model.
Three rejected compile-time shapes and packaged consumer passed.

`benchmarks/subtract_with_carry.mojo` uses seed 20261223, 65536 sequential
draws per sample, consumed wrapping checksum, construction excluded, one
thread, two warmups and seven samples. Engine storage p UInt64 words,
cursor and carry; same M2 Pro compiler and flags as E017. All 28 checksums
match. Scalar medians per configuration 10.60, 11.55, 9.00, 13.00 ns;
Boost 10.37, 4.06, 4.04, 2.99 ns. A test specialization for width<64
computed borrow via recent < old+carry, safe because old+carry <=2^63.
It passed all tests and reference records but yielded 16.24, 17.58, 13.70,
8.42 ns. Retain the original uniform comparison and unsigned-wrap value
calculation, with alternative source and raw panels retained in ignored
evidence. Shared-load variation is substantial, and cross-architecture
verification remains pending.
