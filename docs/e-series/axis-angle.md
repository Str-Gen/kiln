# Axis-angle rotations

`rotation_quaternion(axis, radians)` accepts a three-coordinate Float64
VectorRead with finite nonzero axis and a finite signed angle. Scale by
maximum axis magnitude before taking its Euclidean norm (bounded after scaling),
then form real component cos(angle/2), vector part sin(angle/2) times normalized
axis. Right-handed rotation convention, axis reversal paired with angle
reversal preserves the quaternion. Zero angle yields identity on a valid axis.
Zero axis is rejected even at zero angle. O(1) reads and arithmetic, fixed
scratch and result, no mutation/retain. Tests basis angles, scale invariance,
unit norm, signed angles, custom VectorRead and nonfinite/zero rejection.
Boost.QVM rot_quat on matched moderate inputs and predefined floating budgets.

Reference: [Boost.QVM quat_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/quat_operations.hpp),
`rot_quat`, Boost Software License 1.0, [pinned sources](fixed-vector.md).
The pinned stdlib supplies trig and square root, without a corresponding
axis-angle rotation API. Native normalization scales the axis before its
norm, extending the finite domain beyond QVM's direct sum of squares. For
seed 0–255 use axis (seed%5+1,seed%7-3,seed%11-5) and angle
(seed-128)*0.125 radians. Emit seed, component index, quaternion coordinate.
Require finite values, identical keys, and absolute error <=1e-13+
1e-13*abs(reference), declared before execution. Mac arm64: all 1024 records
passed, maximum error 2.22e-16. Raw native/Boost SHA-256 respectively
`96e49bee5f9b0b43c61d2d882acebd1026e6b8493a38e248a3894131ea30fe96` and
`04ea5fa5a0d51b5d52758af4cd0fd8d6844c68e635635d20f15af5abf687929f`.
Separate compiles rejected invalid axis dimension and coordinate type.
AMD verification pending.

`benchmarks/axis_angle.mojo` uses the 256 axes and angles above, 4096 calls
per sample, cyclic input indices, consume all four quaternion coordinates,
exclude construction, one thread, two warmups and seven samples. Input
storage 32 bytes per fixture and constant-size result/scratch. Native
`-O3 --fp-mode contract=off` and C++17 `-O3 -DNDEBUG -ffp-contract=off` on Apple
M2 Pro, Mojo 1.3.0 and Apple clang 21. Checksum tolerance declared before
execution 1e-9+1e-12*abs(reference), all seven agreed exactly. Native median
45.65 ns (40.04–62.74 ns range), QVM 28.68 ns (28.64–45.26 ns range).
Preliminary under shared load, with different normalization/error domains.
No speedup claim.
