# Quaternion Hamilton arithmetic

E013 adds `Quaternion(w,x,y,z)` owning four finite binary64 components in
real-first order. Zero is a valid algebraic value. Checked methods validate
input coordinates, including publicly edited fields. `conjugate` negates the
vector part. `hamilton_product` returns self*other in Hamilton order, computing
each signed four-product coordinate with one final rounding. It rejects
nonfinite inputs and unrepresentable rounded output. `normalized` and `inverse`
reject zero magnitude. Scale by maximum absolute coordinate first, compute
the sum of squared ratios (bounded between 1 and 4), then normalize or form
the conjugate ratio divided by the squared sum and scale. This avoids overflow
of an unscaled sum of squares. Underflow follows binary64 arithmetic. All
operations have O(1) fixed-word time, fixed-size result and scratch, and leave
inputs unchanged. Copying a quaternion has independent value semantics.

The general Hamilton path reuses Kiln's existing exact binary64 product
accumulator, preserving cancellation and avoiding unrepresentable intermediate
products. Four signed products require constant bins. A specialized scalar
path is selected only when both inputs lie on an exactly representable dyadic
lattice: each maximum magnitude has frexp exponent e in [-480,480] and every
component times 2^(25-e) is an integer, with no nonzero component lost by
scaling. The scaled integer magnitudes are below 2^25, hence each product is
below 2^50 and a signed sum of four is below 2^52. Actual product exponents
remain in the normal finite binary64 range. All products and partial sums
therefore have exact ordinary binary64 representations. Canonicalize exact
zero as in the general accumulator. The path is derived from representability,
with the general accumulator retained for every other input. No vendor-specific
code or thresholds are used.

Native tests cover basis multiplication order, exact signed small products,
scaled inverse identities in both orders, normalization over scales 1e-300
through 1e300, lattice exponent boundaries and mixed-magnitude fallback,
zero/nonfinite inputs, output overflow, and tiny unrepresentable inverses.
The pinned stdlib does not provide the quaternion value and checked algebra
contract. The exact product accumulator is reused from existing native code.

Reference: [Boost.QVM quat_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/quat_operations.hpp),
Boost Software License 1.0, [pinned sources](fixed-vector.md). For seed 0–255,
construct a=(seed%5+1,(seed%7-3)/4,seed%3-1,(seed%11-5)/2) and
b=(seed%13-6,(seed%3-1)/2,seed%7-3,(seed%5-2)/4). Compare a*b and inverse(a),
then the product after componentwise scaling a by (0.1,0.3,0.7,0.9) and b by
(0.9,0.7,0.3,0.1). Emit (seed,operation,coordinate,value). Predetermine finite
values, identical keys and absolute error <=1e-13+1e-13*abs(reference).
All 3072 Mac arm64 records passed, maximum absolute error 1.78e-15, with
identical native raw output before and after the lattice specialization.
Native/Boost raw SHA-256 respectively
`0df1a6fd3d9142e52472e8f0289f97cdb336f7f7d58b0fbb9c36ab2a19dff5ed` and
`a1043e2630afcd4cbed4892389b57b67cc4a969ed11d8f14c80d294b6d7bd00a`.
AMD verification pending.

`benchmarks/quaternion.mojo` uses the same 256 pairs for each of the three
operations, 4096 calls per sample cycling indices, consumed sum of four result
coordinates, two warmups, seven samples, one thread and construction excluded.
Storage is 32 bytes per quaternion and constant accumulator scratch.
Native `-O3 --fp-mode contract=off` and C++17 `-O3 -DNDEBUG -ffp-contract=off`.
Declare checksum tolerance 1e-9+1e-12*abs(reference); all 21 rows passed on
Apple M2 Pro, Mojo 1.3.0 and Apple clang 21, max abs error 3.41e-13.
Baseline native medians for the lattice Hamilton product, inverse and general
floating Hamilton product were 1094.24, 8.54 and 783.69 ns. Specialized medians
51.76, 6.10 and 695.80 ns; QVM 19.00, 11.42 and 13.38 ns. The QVM product uses
ordinary rounded arithmetic with a narrower robustness contract. Raw baseline,
updated results and baseline source are retained in ignored evidence.
Preliminary under shared load; cross-architecture performance remains pending.
