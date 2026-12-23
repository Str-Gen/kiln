# Faure quasi-random sequence

Choose smallest prime base >=dimension, use radical-inverse digits of index
and successive Pascal-matrix transforms modulo base for later coordinates.
Support compile-time dimension with fixed point array, UInt64 index, direct
seek (reject overflow) and deterministic restart, no borrowed output state.
Compute binomial coefficients modulo prime for digit length; avoid overflow
via wide arithmetic or bounded dimension. Complexity O(d*L²) time and
O(L²+d) storage where L=base-digit count. Compare Boost sequence starting
at its exact first point; independently check low-dimensional rational
prefixes and each coordinate range. Include dimension one, two, prime
boundary, high index and exhaustion. Float outputs with predeclared finite
abs+relative budgets.

Native `FaureSequence[dimension]` supports 1..65521 dimensions and all
UInt64 indexes. Prime base is computed by compile-time trial division
rather than a stored prime table; Pascal coefficients are stored up to
Lmax = number of digits of UInt64.max in that base. `seek(index)` selects
the next point index, including zero and UInt64.max. After emitting the
last representable index, report exhaustion until seek. Each point uses
low-order-first digits, applies the transpose-Pascal transform in increasing
index order (updating a lower-index digit does not affect later sums), and
uses Horner evaluation for radical inverse. Values mathematically below
one that round to one are clamped to the largest Float64 below one.
Stored coefficients O(Lmax²) and construction time O(Lmax²), compile-time
prime selection separate. Per-point O(L+(d-1)*L²) arithmetic for L active
digits, owned output O(d) and fixed scratch O(Lmax). Integer sum of at most
64 products each below 65521² fits UInt64. No pinned stdlib Faure counterpart.

Reference: [Boost.Random faure.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/faure.hpp),
revision/license as recorded in [E017](lcg.md). Use dimensions 1,2,3,8,
seek at 0,17,1024,65500,2^60 and emit each coordinate of 32 points. Compare
finite keyed records within abs 1e-13+1e-13*abs(reference), declared before
execution. Mac all 2240 records passed, max absolute error 4.44e-16, native
SHA256 `173aeb9afefd9eb34ad5cd190a1fbaa6e0963a1983168cbf159274bc1727cb04`,
Boost `29b872b022febda9242167d6596f7b42e84f7ca04e23be1e28ac0102a7b75142`.
Known 2D prefixes, direct radical inverse, direct Pascal powers via
C(j,i)*d^(j-i), restart, exhaustion, negative compile and consumer passed.

Transposed stored coefficients make each inner dot access contiguous;
operations and recurrence are identical and native raw output is byte
identical. `benchmarks/faure.mojo` seeks at 17, consumes all coordinates
for 4096 points per sample, construction/seek excluded, one thread, two
warmups and seven samples. Same M2 Pro compiler and flags as E017. All 28
checksums matched exactly (predeclared budget 1e-8+1e-12*abs(reference)).
Native baseline medians 72.75,150.39,137.21,146.97 ns/point; transposed
57.37,150.63,139.16,112.30 ns; matched final Boost 134.94,352.28,475.00,
398.44 ns. Raw baseline/optimized panels retained. Shared-load variation,
preliminary; AMD verification pending.
