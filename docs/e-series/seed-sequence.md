# Seed material expansion

Expand an immutable span of UInt32 seed material into a mutable span of
UInt32 words by the standard seed-sequence algorithm (the explicit Boost
seed_seq recurrence). Empty output returns immediately, empty input is a
valid seed. Require disjoint input/output origins (or make independent owned
copy in SeedSequence constructor if supporting aliased inputs). No global
random state. `SeedSequence` owns a List copy of input; copy independent;
`generate(output)` deterministic repeated calls. Initial constant then two
mixing phases using modulo 2^32 arithmetic, output indices modulo n and
standard t thresholds, p/q. O(s+n) time, O(s) stored material, O(1)
extra scratch. Test n=1/2/3/7/38/39/67/68/622/623, empty input/output,
long input short output, high-bit words, independent model/golden trace,
copy and repeated generate. Boost comparisons nonempty output (pinned Boost
empty range loop has modulo zero), exact output with same seed sequences.

Reference: [Boost.Random seed_seq.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/seed_seq.hpp), revision and license as recorded in [E017](lcg.md).
Compare material lengths 0,1,3,7,128 with word i = 2654435761*i+0x80000000
modulo 2^32, and output lengths 1,2,3,6,7,38,39,67,68,622,623,624.
Emit seed length, output length, index and word. Mac exact 10500-record
match, SHA256 `bd951f26eead0e663c8ef2c568738e38e51d4d248fead3afcfb3f4dc3cbbb83f`.
Empty output tested independently since pinned Boost's empty range would
enter its mixing loop with modulo zero. Native tests compare independent
explicit-index phase model across all size thresholds, repeated generation,
copy and mutation of original seed after construction. Packaged consumer
passed. Pinned stdlib Philox owns its own seed/state and does not provide
this seed material expansion.

For phase index i in [0,n) and offset p or q in [0,n), the wrapped index can
be calculated by subtracting n-offset when i>=n-offset and adding offset
otherwise. This avoids division and keeps intermediate values below n.
All tests, exact traces and 28 benchmark checksums agree with the baseline.
`benchmarks/seed_sequence.mojo` uses eight material words with the same
pattern and output lengths 4,64,624,4096. Repetitions floor(65536/length),
consume one indexed result per expanded sequence, construction and output
allocation excluded, one thread, two warmups and seven samples. Stored seed
8 UInt32 words, caller-owned output and constant scratch. Same M2 Pro compiler
and flags as E017. Native baseline medians 105.71,1095.70,9685.71,56312.50
ns/expansion, optimized 89.17,1041.02,9419.05,54812.50 ns; matched final
Boost 154.45,1207.44,9321.83,54450.50 ns. Raw panels and baseline source
retained. Shared-load variation and AMD verification pending.
