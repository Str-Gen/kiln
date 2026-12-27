# Reproducible word streams

Use these engines for simulations. Supply a UInt64 seed, or one
seed per lane. A zero seed selects the Boost.Random default
0xA164B43C8F634A13. These two seeds give identical streams.
All other seeds start from their own bits. Engines own all state.
Copies resume at the same position and advance independently.

## One sequence or several

[SplitMix64](../examples/splitmix64.mojo) has one counter.
`next_word()` returns the next UInt64. `discard(n)` skips n words
in constant time even if the counter wraps. `fill[width](output)`
writes exactly one consecutive sequence to a mutable span. The
width changes how many words are computed together. The sequence
and final position are invariant.

`Xoshiro256[width](seeds)` keeps a separate four-word state for
each lane. Each call returns a row. At width one, a row is a
scalar. At larger widths, pass a SIMD vector of seeds. For each
lane, the sequence is identical to a width-one engine with that
seed. Equal seeds give equal results. Distinct seeds alone do
not guarantee disjoint subsequences.

| Output | Next row | Fill a mutable span of rows | Example |
|---|---|---|---|
| UInt64 plus-plus | `next_pp()` | `fill_pp(rows)` | [Parallel streams](../examples/xoshiro256pp.mojo) |
| UInt64 star-star | `next_ss()` | `fill_ss(rows)` | [Word buffer](../examples/xoshiro256ss.mojo) |
| Float64 in [0,1) | `next_double()` | `fill_double(rows)` | [Estimate π](../examples/xoshiro256d.mojo) |

Each output uses the current state and advances it exactly once.
Switching transforms continues from that same position. Both
`SplitMix64` and `Xoshiro256[1]` implement `RandomWordEngine`.
The latter uses plus-plus for `next_word()`. Pass either engine
to `random_bits[64]` or to a sampler taking a mutable word source.

Choose 1, 2, 4 or 8 lanes, with one as the default. A fill of n
rows consumes n draws per lane. Empty spans preserve state.
Time is O(1+n) for fixed width, with O(width) state and scratch.
No calls allocate or retain the output. Use a separate owner per
concurrent consumer.

[Equations, exact comparisons and timings](e-series/review-wave55.md)
