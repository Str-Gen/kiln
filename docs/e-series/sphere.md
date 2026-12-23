# E032 · Uniform directions

[Example](../../examples/sphere.mojo) · [Tests](../../tests/test_sphere.mojo) ·
[Implementation](../../src/datastructures/continuous_sampling.mojo) ·
[Driver](../../benchmarks/sphere.mojo)

`sample_unit_sphere[d](engine)` returns an owned `Array[Float64, d]` on
the unit sphere in d-dimensional space. The caller supplies independent
uniform words through [RandomWordEngine](independent-bits.md). Only the
engine advances. Positive d and a positive power-of-two width are checked
at compile time. No heap storage or global state is needed.

| d | Construction | Packed words requested per point |
|---|---|---|
| 1 | Equally likely +1 or −1 | One bit |
| 2 | Uniform angle on a circle | One 53-bit word |
| 3 | Uniform height in [−1,1) and independent longitude | Two 53-bit words |
| ≥4 | Normalize independent standard normal coordinates | One 52-bit and one 53-bit word for each of ceil(d/2) pairs |

In three dimensions the surface area between two heights is proportional
to their difference. Sampling a polar angle uniformly would put too much
mass near the poles. In higher dimensions, Box–Muller maps independent
uniform inputs to normal pairs. Their joint density depends only on
squared distance, so removing the norm leaves a uniform direction in
the continuous model. Discarding the unused final sine for odd d preserves
the other marginals. Finite words discretize each transform. This uses
the independent-draw model of CLRS, fourth edition, chapter 5.

Use radial inputs (k+1/2)·2⁻⁵², 0 ≤ k < 2⁵². These are exactly representable,
strictly between zero and one. The transformed radius lies between 2⁻²⁶
and 9. At least one complete pair survives, so direct squared-norm
accumulation avoids overflow and a zero divisor even at either grid
extreme. No retry loop is needed outside the source's unbiased bit packing.
The expected time is O(d) for independent uniform bounded-cost words.
Rejection in the source adapter can take unbounded time.

`sample_unit_sphere[d, width](engine)` groups normal pairs into SIMD
blocks. The default width one is the scalar baseline. Use
`simd_width_of[Float64]()` to request the compilation target's width.
Complete blocks consume alternating radial and angular words in the same
order as the scalar loop. Remaining pairs use width one. The last unused
coordinate is always discarded. The result occupies O(d) space and the
temporary vectors O(width). There is no alignment requirement on caller
data. Use `--fp-mode contract=off`. The discrete engine state after a draw
is independent of width. Elementary functions and rounding may change the
last bits of coordinates across targets.

## SIMD angle calculation

The scalar path uses the standard sine and cosine. For full vector
blocks, multiply each unit input by four and subtract the nearest
integer quarter-turn before multiplying by π/2. This leaves an angle x
between −π/4 and π/4. Compute sine through degree 17 and cosine through
degree 16 by two interleaved Horner recurrences in −x². The reciprocal
factorials are compile-time constants. Undo the removed quarter-turn
by swapping and negating components as required.

The first omitted terms bound truncation in exact arithmetic by
(π/4)¹⁹/19! < 8.4·10⁻²⁰ and (π/4)¹⁸/18! < 2.1·10⁻¹⁸. Rounding error is
larger. The tests compare the transformed angles surrounding every
multiple of 1/8 turn with the scalar functions. Separate multiply and
add operations avoid software FMA calls in this calculation on targets
without native FMA. Word gathering and pair output unroll by at most
one target register. The transform is shared across dimensions.
See the [measurements](review-wave08.md#measurements).

The [pinned random package](piecewise-constant.md#finite-precision)
provides normal variates but no uniform sphere operation. Native tests
check scripted directions, draw counts, scalar and SIMD coordinates
within 10⁻¹⁴ and exact engine continuation. Compare the moments of
[Boost.Random uniform_on_sphere](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/uniform_on_sphere.hpp)
using the [shared panels](../references.md#continuous-sampling-panels).
Its low-dimensional disk rejection and normal generator consume words
differently.
