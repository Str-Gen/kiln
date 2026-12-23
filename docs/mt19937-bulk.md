# Bulk MT19937 output

[Source](../src/datastructures/random_engines.mojo) · [Example](../examples/mt19937_bulk.mojo) ·
[Tests](../tests/test_mt19937_bulk.mojo) · [Benchmark](../benchmarks/mt19937_bulk.mojo)

`engine.fill[width](Span(words))` writes consecutive UInt32 outputs into
an exclusively borrowed span. It advances the [existing MT19937 engine](e-series/mt19937.md)
by exactly the length of the span, including across block refreshes. An
empty span leaves the engine untouched. No reference survives the call.
The scalar default is one. A positive power-of-two width such as
`simd_width_of[UInt32]()` groups independent lanes. Width, offset and
chunking have no effect on the resulting stream. Use it for simulation.

## Which words can run together

The 624-word state refresh combines the high bit at i with the low 31 bits
at i+1. Shift that value right by one. XOR the distant state word and, if
the combined word was odd, `0x9908B0DF`. The two regions have different
dependencies.

* At i = 0 through 226, the distant word is the old word at i+397.
* At i = 227 through 622, it is the already refreshed word at i−227.
* At 623 the next and distant inputs are the refreshed words 0 and 396.

The widest refresh group is 128 words, the largest power of two below
the shorter dependency distance. Within each full group load all three
windows before the store. A later group can then read any earlier
refreshed inputs. Scalar tails handle each region separately and the last
word uses its own rule. This preserves the scalar recurrence by induction
over groups.

Tempering has no inter-word dependency. Until the next refresh, process
only the smaller of the remaining destination and the remaining state.
Apply the four shift/XOR stages independently in complete vectors and
then in single lanes. Loads and stores require only UInt32 alignment.
Advancing both cursors by that chunk establishes the same state and
prefix as repeated next_word calls.

For n draws, at most ceil(n/624) blocks need refresh if n is positive
and the current state may be exhausted. Work is O(n+624) worst case,
amortized O(1) per draw over a stream. The engine retains 624 words and
a cursor. Scratch is O(width) and the caller owns the output. There is
no per-call allocation.

The native tests include an independent growing recurrence for next_word,
every starting cursor, splits, offset storage with sentinels, copies,
discard and reseeding. The standard library exposes a different generator
and no identical MT19937 stream. The
[Boost.Random comparison](references.md#hash-and-bulk-data-panels) and
[local measurements](f-series/review-wave01.md) cover bulk output and
the next scalar draw.
