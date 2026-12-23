# E030 · Piecewise constant sampling

[Example](../../examples/piecewise_constant.mojo) ·
[Tests](../../tests/test_piecewise_constant.mojo) ·
[Implementation](../../src/datastructures/continuous_sampling.mojo) ·
[Driver](../../benchmarks/piecewise_constant.mojo)

`PiecewiseConstantSampler(Span(knots), Span(weights))` takes n+1 finite,
strictly increasing Float64 knots and n finite, nonnegative **density
heights**, with n ≥ 1 and at least one positive height. Every adjacent
difference must be finite. For instance, height one on [0,1] and [1,4]
gives the second interval three quarters of the probability.

Construction copies the knots and integrates the heights in O(n) work,
owned storage and temporary space. Invalid shapes, endpoints or masses
raise without changing either input. Copies own independent buffers. No
borrow escapes. Use round-to-nearest binary64 with gradual underflow and
`--fp-mode contract=off`.

## Shared inverse transform

`from_unit(u)` accepts finite u in [0,1]. Zero returns the first occupied
left endpoint. One returns the last occupied right endpoint. A single
occupied interval uses u directly. Otherwise multiply u by the scaled
total and find the **first** prefix strictly larger than the target. An
exact interior boundary therefore selects the next occupied interval,
skipping any gap. A target that rounds to the total uses the last endpoint.
Rescale the mass within the interval to t in [0,1]. The constant density
places the result a fraction t along the interval. Use the nearer endpoint
to avoid subtracting two almost equal large coordinates near a boundary.

Binary search halves the candidate interval range each time. Prefixes
never decrease and a positive interval always advances the sum. Thus the
selected interval has positive mass and a nonzero denominator. Queries
take O(log(n+1)) time and O(1) scratch with no allocation or mutation.
This uses the binary search invariant of CLRS, fourth edition, §2.3.

`sample(engine)` advances the caller's [word engine](independent-bits.md)
using `random_bits[53]` times 2⁻⁵³. Its grid is half-open even though the
deterministic transform accepts both endpoints. With independent uniform
bounded-cost words the expected cost is O(log(n+1)). Chunk rejection can
take arbitrarily many draws. Sampling leaves the distribution unchanged.

## Finite precision

Decompose each width and density with `frexp`, multiply their significands
and add the exponents. A shared power-of-two scale puts the largest mass
in [1,2). This keeps a wide low interval and a narrow high interval
comparable even when their widths and heights separately span 600 decimal
orders of magnitude. For a normalized significand in [0.5,1), an exponent
below −1074 always rounds the result to zero. Reject it **before** calling
`ldexp`. For exponents −1074 through −1023, factor out 2⁻¹⁰²² in a second
step. Both powers passed to the pinned stdlib then have normal exponents.
Reject any positive mass that rounds to zero or fails to increase its
prefix. This prevents a silent loss of support. Prefixes still round, and
the finite grid can miss an interval smaller than a grid step.

The pinned [stdlib random package](https://github.com/modular/modular/blob/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/random/__init__.mojo)
offers uniform and normal draws. The native tests use independent inverse
fixtures, exact endpoints, scaled masses, the smallest subnormal unit,
and fixed-seed frequencies. The [Boost.Random reference](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/piecewise_constant_distribution.hpp)
takes interval **masses**. Pass width times height to that constructor.
See the [sampling comparison](../references.md#continuous-sampling-panels)
for the common inputs and statistical checks.
