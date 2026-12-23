# Signed 3D cross product

E007 adds `cross_product[Policy](a,b)` for two `VectorRead` sources of
compile-time dimension three and matching policy coordinate types. The
default `ExactInt64Cross` returns three signed-128-bit coordinates from
signed-64-bit inputs. For two products p and q, each lies in
[-(2^126-2^63),2^126], so p-q fits the signed-128-bit domain. Compute the
three oriented 2x2 determinants. The exact cross product is orthogonal to
both operands, antisymmetric, and zero on parallel operands.

`CheckedFloat64Cross` accepts finite coordinates and rejects nonfinite
intermediate products or subtraction results. The floating contract uses
ordinary rounded arithmetic with compiler contraction disabled for the
reference and test panels. Cancellation and underflow follow that arithmetic;
small absolute errors are possible when cancellation occurs. The
`CrossProductPolicy` trait allows callers to supply another arithmetic
implementation with associated input and output types. The source vector
trait and arithmetic policy are independent. Require the policy to implement
its declared difference of products without changing inputs. Both operations
perform six coordinate reads, six multiplications and three subtractions
for the built-in policies, constant time and fixed-size result/scratch
excluding element and policy costs. No input mutation or retained references.
Invalid dimensions/types fail compilation; read/policy errors propagate.

There is no matching stdlib vector-trait cross-product operation in the
pinned stdlib. Native tests independently enumerate the alternating
three-index tensor on 729 pairs of [-1,0,1]^3 vectors, verify orthogonality
and reversed signs, check signed extrema, custom vector and arithmetic
conformance, near cancellation, underflow, NaN, infinity and overflow.

Reference: [Boost.QVM vec_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/vec_operations.hpp),
Boost Software License 1.0, [pinned sources](fixed-vector.md). For each
ordered pair of small vectors above, call QVM cross in signed-64-bit and
Float64 (components divided by four). Emit each exact integer coordinate and
the floating coordinate multiplied by 16 and converted to signed integer.
The domain uses exactly representable dyadic values. All 2187 records matched
on Mac arm64, SHA-256
`a84876f8f843113a0b9cc87c8936b9225b8e5bb04c55ddf09bd19a4d4ddd91ab`.
Separate compiles rejected mismatched dimensions and coordinate policy.
AMD verification pending.

`benchmarks/cross_product.mojo` uses the E001 wrapping recurrence and generates
three-coordinate pairs from the upper 32 bits modulo 65536 minus 32768,
interleaving the two input vectors. Preallocate 64, 4096 and 65536 pairs;
repeat each input array for 65536 operations per sample and consume the sum
of all three result coordinates. Two warmups, seven samples, one thread,
48n input bytes plus container overhead and constant scratch. Use native
`-O3 --fp-mode contract=off` and C++17 `-O3 -DNDEBUG -ffp-contract=off`.
Apple M2 Pro, Mojo 1.3.0 and Apple clang 21 produced identical checksums for
all 21 rows. Native medians 8.87, 2.40 and 2.38 ns; Boost 18.70, 9.82 and
7.65 ns. The QVM comparator uses signed-64-bit output on this small domain,
where all results are representable. Preliminary timings under shared load;
no general speedup claim.
