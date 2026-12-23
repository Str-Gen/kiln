# Shuffle table engine

ShuffleOrderEngine[E,capacity] owns base and fixed table capacity>0. Fill
capacity words then one current selector. Every draw chooses floor(capacity*
(y-min)/(max-min+1)) using UInt128 exact arithmetic (base range up to 2^64),
returns old table slot, replaces with next base draw, updates selector to
returned word. O(capacity) seed construction, O(1) word operations/draw, one
base draw per step, fixed capacity storage and independent copy. Test
scripted source with exact draw counts, bound extrema, capacity1, wider
ranges, hand-stepped list model, reseeding by reconstruction, copies and
skips. Boost comparison on matched scalar-seed and capacity configurations;
verify full-width behavior independently if Boost reference unsupported.

Reference: [Boost.Random shuffle_order.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/shuffle_order.hpp)
and `detail/large_arithmetic.hpp`, revision and license as recorded in
[E017](lcg.md). Use const base reference to select Boost's copy constructor.
Compare capacity1 MT19937, capacity97 LCG (48271,0,2147483647), capacity19
LCG (3,5,31), capacity13 LCG (6364136223846793005,1442695040888963407,
18446744073709551557), seeds 0,1,331,UInt32.max. Emit 2048 draws, copy and
advance 625 steps, emit 128 copied words and 128 original words. Mac exact
36864-record match, SHA256
`5b6539c8392404b249f28e67cce968eda8f8e0489da2a951f32650ade2bf3e42`.
The original mode3 used wrapping modulus zero and diverged at its first
record. Pinned Boost forms its divisor in UInt64, where 2^64 wraps to zero;
`muldivmod` computes a normalization shift from that zero divisor, shifting
away significant bits of the offset. Native uses exact widened cardinality.
Retain both original traces (native SHA256
`6a42a4998515114a7749934d59cd5767dad04d48e3c15ab8bdd17ade50765253`, Boost
`f7bd465a7617bc8dd2936e5fd76891767542c62bfcb3b4a241d1ce246c192ba4`).
The independent native model computes the quotient by repetitive modular
addition, counting wraps, for full-width and finite cardinalities. Custom
counter checks draw counts, and zero-capacity compile rejection and packaged
consumer passed.

Capacity one always selects index zero. For other capacities with
cardinality <= UInt64.max and (cardinality-1)*capacity <= UInt64.max,
compute exact index using UInt64 arithmetic. Otherwise retain UInt128
arithmetic. All previous contract tests, matched traces and 28 benchmark
checksums agree. `benchmarks/shuffle_order.mojo` uses seed 20261223, 65536
returned draws per sample, consumed wrapping checksum, construction excluded,
one thread, two warmups and seven samples. Engine storage base state,
capacity UInt64 entries and selector. Same M2 Pro compiler and flags as
E017. Native baseline medians 4.99,19.06,24.52,17.91 ns; optimized
3.91,7.03,23.07,18.30 ns; matched final Boost 6.22,14.10,9.05,16.24 ns.
Shared-load variation, preliminary measurements. Baseline source and raw
panels retained. AMD verification pending.
