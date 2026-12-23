# Block decimating random engine

Own a caller-supplied copy/move of a RandomWordEngine (Copyable and Deinitable).
DiscardBlockEngine[E,total,used] requires 0<used<=total at compile time. Emit
first used outputs per total draws, skip gap immediately before the first
output of next block; no hidden construction draws, base bounds preserved.
Constructor takes ownership. Copy independent base and phase. next_word()
performs exactly one base draw except at a block transition (total-used+1),
amortized total/used draws per output. discard loops output-equivalent
steps; expose immutable base reference if origin semantics allow for draw
counts, no mutable base access that could silently desynchronize phase.
Test custom counter engine and LCG/MT, blocks equal, used=1, phase copy,
manual skip, trait chaining. Boost discard_block_engine exact traces and
benchmarks. No performance guarantee beyond base operations.

Reference: [Boost.Random discard_block.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/discard_block.hpp), revision and license as recorded in [E017](lcg.md).
Compare MT19937 with (total,used) = (7,3), LCG (48271,0,2147483647)
with (24,10), MT19937 with (5,5) and (5,1). Explicitly pass a const
reference to the already seeded Boost base to select the copy constructor;
its mutable seed-sequence overload otherwise changes the starting stream.
Seeds 0,1,331,UInt32.max. Emit 2048 draws, then copy and advance 625 steps,
emit 128 copied words and 128 from original. Mac exact 36864-record match,
SHA256 `10f01eaaf00bcb582e1138ad7e657029b5d2b347285565c913d37b597e501ec7`.
Custom counter verifies exact draw counts, independent LCG hand steps and
nested MT19937 adapters verify composition. Two rejected compile-time shapes
and packaged consumer passed.

When total==used there is no gap, and phase cannot affect any observable
operation; a compile-time branch omits phase updates in that configuration.
Baseline and optimized traces and all 28 benchmark checksums agree.
`benchmarks/discard_block.mojo` uses seed 20261223, 65536 returned draws per
sample, consumed wrapping checksum, construction excluded, one thread,
two warmups and seven samples. Engine storage base state plus phase, fixed
scratch. Same Mac M2 Pro compiler and flags as E017. Native baseline medians
6.61,21.68,3.80,12.97 ns in stated configuration order, optimized
7.80,21.55,3.07,12.42 ns, matched Boost 11.08,18.14,3.09,11.03 ns.
Equal-block mode improves in this panel; other performance variation reflects
shared load and requires replay. Raw panels and baseline source retained.
AMD verification and cross-architecture performance remain pending.
