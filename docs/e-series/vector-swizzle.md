# Alias-safe component permutations

E006 adds `swizzle[indices...](source)` to read a compile-time sequence of
valid source indices, including repetitions, into an independent fixed-size
array. Its result length must be positive. `assign_swizzle[indices...](dest,
source)` requires a mutable fixed vector view and a distinct source accepted
by the borrow checker, matching coordinate types, and exactly as many source
indices as destination coordinates. For the aliased case use the single-view
`assign_swizzle[indices...](view)` overload. Passing the same mutable origin
twice is rejected by the pinned compiler. The single-view form retains the
same in-place capability without bypassing the origin checks.

Materialize all selected source coordinates before writing any destination
coordinate. This prevents a write from affecting a later source read,
including repeated indices. The raising Array initializer destroys a partial
snapshot on read failure and the destination is unchanged. The actual
replacement copies values from the independent snapshot. All indices and
lengths are validated at compile time. Time is O(k) coordinate accesses,
copies and replacements and scratch/output storage O(k) for k selected
coordinates. Include element copy and destruction costs separately. The
operations retain no source references; writes affect aliases of the mutable
view through ordinary coordinate replacement.

Native tests compare all 27 three-coordinate selections with an independently
indexed original array, exercise a custom vector source with a failing read,
and check owned string replacements. The pinned stdlib Array and Span support
copying and indexing; their APIs do not expose this compile-time sequence
and failure-atomic assignment as a single operation.

Reference: [Boost.QVM swizzle.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/swizzle.hpp)
and generated `gen/swizzle3.hpp`, Boost Software License 1.0, [pinned sources](fixed-vector.md).
Use Boost's named three-coordinate swizzle (e.g. ZXY), assign into an
independent std::array snapshot, then assign that snapshot into the source
array. This explicitly matches the native alias-safe semantics. For every
ordered three-index sequence over [0,3) and round 0–127, start with
[11+round,22-round,33+2*round], then emit indices, round and mutated values.
Apple arm64 matched all 3456 records, SHA-256
`63c597574e6951743c9dcd42be5523d2dffb657a77f02f66ba1be71356c59150`.
Separate compiles rejected empty selection, invalid index and shape mismatch.
AMD verification pending.

`benchmarks/vector_swizzle.mojo` cycles ZXY in a three-coordinate signed-64-bit
array starting at [11,22,33] and consumes the first coordinate each of 65536
operations. One thread, two warmups, seven samples, construction excluded,
constant three-coordinate scratch. Native `-O3` and C++17
`-O3 -DNDEBUG -ffp-contract=off` on Apple M2 Pro, Mojo 1.3.0 and Apple clang 21
produced identical checksums. Median native 6.65 ns (6.48–7.68 ns range),
Boost 1.38 ns (1.36–4.73 ns range). Preliminary results under shared load;
no speedup claim.
