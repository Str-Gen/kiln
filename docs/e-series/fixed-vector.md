# Borrowed fixed vector adaptation

E005 defines a fixed-dimension `VectorRead` trait with an associated value-copy
coordinate type and compile-time positive dimension. `FixedVectorView` borrows
an `Array[T,n]`, preserving its origin and mutability, and exposes O(1) checked
coordinate access plus value-copy reads. `vector_array` materializes any
conforming vector into an independent fixed array in O(n) reads and O(n)
output storage. Read errors propagate before the array is returned; the
pinned stdlib raising Array constructor destroys partially initialized values.
The descriptor has O(1) memory, no allocation or element copies. Mutations
through a view or copies of it alias the borrowed array. Keep backing storage
alive and stable. Reject zero dimensions at compilation and invalid indices at
runtime. Test mutable aliases, immutable owning strings, independent copies,
and a custom point conforming to the trait. Boost.QVM vec_traits and C arrays
provide equivalent fixed-size indexed reads and writes for positive dimension.

Use a positive dimension to match Boost.QVM vec_traits and prevent empty shape
specializations in later algebra. The immutable and mutable descriptors use
one source implementation; there is no architecture-specific path.

Reference: [Boost.QVM vec_traits_array.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/vec_traits_array.hpp)
and [vec_traits.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/vec_traits.hpp),
Boost Software License 1.0, superproject
`0a88d6c4156283adb7e9333321bae8c9824a443c`. Use pinned stdlib Array and Span to
preserve borrowing, with a compile-time dimension and trait interface
that Span alone does not provide. Compare QVM's unsigned-size `std::array`
adapter on valid coordinate accesses and writes; the native error and lifetime
rules are checked separately.

For dimensions 1, 3 and 7, repeat 256 rounds. Write coordinate i to
`i*7-3-round`, copy the array, then write `(i+1)*11+round` via an alias.
Emit (dimension,index,current,snapshot) for every coordinate. Native and Boost
matched 2816 records on Mac arm64 with SHA-256
`cb49aabda422c28b0f4e549f7f8de8cee1c933e5f17d267ac6b49399218b8dba`.
Separate compiles rejected empty dimensions and immutable writes. The native
suite also covers a custom vector with a failing coordinate read. AMD pending.

`benchmarks/fixed_vector.mojo` reads dimensions 3, 16 and 64 initialized to
`i*7-3`. Compare checked view reads, direct stdlib Array reads and valid QVM
trait reads at index `iteration % dimension`; consume the sum of all 65536
coordinates. Two warmups, seven samples, one thread, construction outside
timing, O(1) descriptor and scratch. Array storage is 8n bytes in this panel.
Native `-O3` and C++17 `-O3 -DNDEBUG -ffp-contract=off` on Apple M2 Pro,
Mojo 1.3.0 and Apple clang 21 produced identical checksums. Median native
view timings were 3.43, 3.02 and 2.49 ns; QVM 1.41, 0.72 and 0.73 ns.
The unchecked QVM reference and checked native access differ in error policy.
Measurements under shared system load are preliminary. No speedup claim.
