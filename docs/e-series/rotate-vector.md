# Quaternion vector rotations

`rotate_vector(q,vector)` accepts any finite nonzero quaternion and a finite
three-coordinate Float64 VectorRead. Normalize q first, then form standard
right-handed rotation matrix coefficients. Evaluate each row with the exact
binary64 product accumulator from E013 to avoid overflow/cancellation in
intermediate coordinate sums (coefficients themselves are rounded Float64).
Reject nonfinite or unrepresentable result; O(1) arithmetic and fixed scratch,
no input mutation. Sign reversal q/-q and positive scaling preserve rotation
within rounding. Identity, 180-degree exact flips, basis angle, composition
order and extreme coordinates tested. Compare QVM unit quaternion times vector
on moderate matching domains and use declared tolerances for floating results.

The rotation matrix of normalized (w,x,y,z) has diagonal
`1-2*(y²+z²)`, `1-2*(x²+z²)`, `1-2*(x²+y²)` and oriented off-diagonal
terms `2*(xy +/- wz)`, `2*(xz +/- wy)`, `2*(yz +/- wx)`. These coefficients
are evaluated in Float64. The exact product accumulator evaluates each
three-term row once, avoiding intermediate overflow even if products cancel.
Final representability and errors are checked. Quaternion normalization and
matrix formulas are rounded; orientation and norm preservation are subject
to floating error. Validation disables contraction. The existing pinned
stdlib has no matching quaternion rotation API.

Reference: [Boost.QVM quat_vec_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/quat_vec_operations.hpp),
Boost Software License 1.0, [pinned sources](quaternion.md). For seed 0–255,
construct E014 axis and angle, then rotate vector
(seed%7-3,seed%13-6,seed%5-2). QVM uses the unit axis-angle quaternion; native
also normalizes its quaternion before transformation. Emit (seed,coordinate,
value), require finite values, identical keys and absolute error <=1e-12+
1e-12*abs(reference), declared before execution. Mac arm64: all 768 records
passed, max absolute error 5.33e-15. Native/Boost SHA-256 respectively
`3d4bed3033f5a01a5892f1e91a1de5ba2e7f90696e494e1f5c7ad7ad7899c529` and
`759bb6f6b4ec583b305fef3d8db55d9728306ec6b8284452a42a2bd7336909c5`.
Separate compiles rejected invalid dimension and coordinate type.
AMD verification pending.

`benchmarks/rotate_vector.mojo` precomputes the 256 quaternions and vector
fixtures, 4096 calls per sample cycling indices, consumed sum of all result
coordinates, two warmups, seven samples, one thread. Input storage 56 bytes
per fixture and fixed-size accumulator/output scratch. Native `-O3 --fp-mode
contract=off` and C++17 `-O3 -DNDEBUG -ffp-contract=off` on Apple M2 Pro,
Mojo 1.3.0 and Apple clang 21. Checksum tolerance declared before execution
1e-9+1e-12*abs(reference), all seven passed, max difference 9.09e-13.
Native median 994.38 ns (880.37–1246.58 ns), QVM 27.04 ns (27.00–27.26 ns).
Native robust normalization and exact coordinate product sums are more
expensive than the reference unit-quaternion transform. These timings under
shared load are preliminary. No speedup claim.
