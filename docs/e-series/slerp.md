# Short-arc spherical quaternion interpolation

`slerp_shortest(a,b,t)` normalizes finite nonzero input quaternions, requires
finite t in [0,1]. Compute dot product, flip b when dot<0 to select shortest
orientation arc, preserve supplied sign at dot=0 tie. Derive angle from
`2*asin(min(1, norm(a-b)/2))` for stable small-angle behavior. Weighted
interpolation via sinc ratio: weights `(1-t)*sinc((1-t)*theta)/sinc(theta)`
and `t*sinc(t*theta)/sinc(theta)`; sinc(0)=1. This avoids division by tiny
sin(theta) when inputs are coincident. Normalize result, choose endpoints
explicitly (b may be sign-flipped but represents same orientation). O(1)
fixed-space work, caller owns values, no mutation or retained refs. Compare
both q and -q, endpoint and half-angle rotations, near coincidence, orthogonal
and antipodal inputs, invalid t. Boost.QVM slerp180 on matched unit inputs;
compare orientation sign-aligned and normalized within predetermined tolerance.

The dot is used for its sign only. Normalized coordinates have magnitude at
most one, so ordinary four-product and three-addition rounding has absolute
error below 2^-48. For computed |dot| above this conservative threshold,
the sign is therefore correct; otherwise use the exact product accumulator
from E013. This preserves the sign decision near orthogonality while avoiding
constant-bin work on ordinary inputs. The chord norm is evaluated with
max-component scaling. The weights now use the shared
[radian sine ratio](../transcendentals.md#cardinal-sine), evaluated by
a polynomial through x²² at |x| ≤ π/4 and sin(x)/x elsewhere. Weighted
interpolation output is normalized. Validation disables
contraction. The pinned stdlib supplies trig primitives, without a matching
quaternion interpolation operation.

Native tests compare endpoint and half-angle orientations, sign-adjusted
endpoints, q/-q, near-coincident inputs, both signs at the orthogonal tie,
near-orthogonal negative sign requiring the exact accumulator, and invalid
t or zero quaternion. The native near-coincident implementation uses sinc
weights; the QVM near-unit-dot branch uses a linear blend. Compare the
non-near-coincident shared domain separately.

Reference: [Boost.QVM quat_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/quat_operations.hpp),
`slerp180`, Boost Software License 1.0, [pinned sources](quaternion.md).
For seed 0–255 use E014 axis, first angle 0.25, second angle
0.25+(seed%64+1)*0.07, negate the second quaternion on odd seeds, and use
`(seed%17)/16` interpolation parameter. QVM may anchor the output sign to the
second input; align its result sign to the first quaternion. Emit seed,
component and value. Require finite values, identical keys and absolute error
<=1e-12+1e-12*abs(reference), declared before execution. Mac arm64: all 1024
records passed, max absolute error 3.33e-16; native raw output identical
before and after the sign optimization. Native/Boost SHA-256 respectively
`173a86e63dd5ab6560b0588092826ad33b251e1a1762543783fc7c7760f051ee` and
`eb574e13d31834e65466b151a5cb2495ec8f6e4fb37eb4f644cf4b09afa72e73`.
AMD verification pending.

`benchmarks/slerp.mojo` precomputes the 256 endpoint pairs and parameters,
4096 calls per sample cycling input indices, consume all four coordinates,
exclude construction, one thread, two warmups and seven samples. Input storage
72 bytes per fixture and constant-size scratch/output. Native `-O3 --fp-mode
contract=off` and C++17 `-O3 -DNDEBUG -ffp-contract=off` on Apple M2 Pro,
Mojo 1.3.0 and Apple clang 21. Checksum tolerance declared before execution
1e-9+1e-12*abs(reference); all seven exactly matched baseline and QVM. Native
exact-dot baseline median 587.16 ns; guarded-sign implementation 163.82 ns;
QVM 195.64 ns. Baseline source and raw samples are retained in ignored
evidence. Preliminary under shared load; cross-architecture performance
remains pending.
