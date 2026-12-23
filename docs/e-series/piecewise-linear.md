# E031 · Piecewise linear sampling

[Example](../../examples/piecewise_linear.mojo) ·
[Tests](../../tests/test_piecewise_linear.mojo) ·
[Implementation](../../src/datastructures/continuous_sampling.mojo) ·
[Driver](../../benchmarks/piecewise_linear.mojo)

`PiecewiseLinearSampler(Span(knots), Span(weights))` takes **one height
at every knot**. Between successive knots the density follows a straight
line. A pair of adjacent zero heights creates a gap. For instance, knots
[0, 1, 2] with heights [0, 1, 0] give a triangular density of mode one.

Use at least two finite strictly increasing Float64 knots with finite
adjacent widths, equally many finite nonnegative heights and at least
one positive height. Construction rejects violations and unrepresentable
masses. Inputs are borrowed only during construction. The sampler owns
the knots, prefixes and normalized endpoint pairs. Copies are independent.
For n intervals, setup costs O(n) time, temporary space and retained space.

`from_unit(u)` accepts a finite u in [0,1] and returns one Float64 without
mutation or allocation. `sample(engine)` draws 53 bits from an injected
uniform word engine. Only that engine advances. Both use the
[shared prefix search and endpoint rules](piecewise-constant.md#shared-inverse-transform),
including right-hand selection at a gap. Search costs O(log(n+1)) with
O(1) scratch. Sampling has the same expected bound for independent uniform
bounded-cost draws, with no finite rejection bound.

## Inverting a trapezoid

An interval of width h with endpoint heights a, b has area h(a+b)/2.
Omit the common half. Form the sum as max(a,b) times one plus the
smaller-to-larger ratio, then use the [scaled mass checks](piecewise-constant.md#finite-precision).
Normalize the two local heights by their maximum during construction.
Uniform rescaling changes neither the chosen interval nor its conditional
distribution in exact arithmetic.

For local mass fraction t, solve 2ax + (b−a)x² = t(a+b) for the distance
fraction x in [0,1]. Rationalizing gives

```text
x = t (a+b) / (a + sqrt((1-t) a² + t b²)).
```

The left side of the quadratic increases throughout the open interval.
Its endpoints bracket every valid target. If t exceeds 1/2, reverse the
interval, swap a and b and use 1−t. This keeps small tail probabilities
in the calculation. Constant heights use linear interpolation and a zero
starting height gives sqrt(t). For a tiny t and a tiny starting height,
compute the root with `hypot` to avoid squaring away a significant term.
For a factor below one, multiply the width by t before shrinking it.
For a larger factor, form the distance fraction first to avoid overflow.
A pointwise correct-rounding guarantee would require a stronger arithmetic
model. Compile with `--fp-mode contract=off`.

Native tests integrate the returned points independently, exercise all
35 nonzero pairs of integer heights from zero through five, check mutation
of the original arrays, and compare the triangular case against the same
random stream. Neither the [pinned random exports](piecewise-constant.md#finite-precision)
nor the existing discrete alias table implements this transform.
[Boost.Random](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/piecewise_linear_distribution.hpp)
uses the same knot heights and a different draw sequence. Compare the
[distribution of outputs](../references.md#continuous-sampling-panels).
