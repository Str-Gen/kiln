# Mixed partial derivatives

[Implementation](../src/datastructures/mixed_jet.mojo) · [Boost.Math panels](references.md#boostmath-mixed-partials)

## E285 · Coordinate and mixed seeds

Use `MixedJet[d,w]` for d = 1…16 input coordinates and w = 1
(default), 2, 4 or 8 independent Float64 lanes. Each lane holds
the value, d first partials and d(d+1)/2 second partials of a
scalar function at a point. Store actual derivatives, including
the diagonal. By symmetry of mixed partials for a twice
continuously differentiable function, only the lower triangle
is needed. This complements the [univariate Taylor expansion
and first-order reverse tape](automatic-differentiation.md).

Let J be the chosen specialization.

- `J(value)` creates a constant and `J.variable(value,i)` adds
  the unit gradient at zero-based coordinate i.
- `J.seeded(value,g,h)` copies a gradient and arbitrary symmetric
  curvature. Use `J.Gradient` and `J.Curvature`, arrays of
  `J.Vector` lanes. Supply h in lower-row order. For row i,
  column j ≤ i the index is i(i+1)/2+j because the preceding
  row lengths are 1 through i. For d = 2 supply xx, yx, yy.
- `value()`, `first(i)` and `second(i,j)` return owned vectors
  in O(1). The latter reflects the upper triangle into the lower
  one. `gradient()` copies all first partials in O(d).
- Addition, subtraction and negation operate field by field by
  linearity of differentiation. Construction, copying and these
  operations use O(d²) work and storage at fixed width.

No operation retains or modifies input storage. The caller must
supply derivatives consistent with the chosen expression.
Invalid axes raise `DifferentiationError.invalid_derivative(i)`
in argument order. Nonfinite seeds raise `nonfinite_input()`
and nonfinite arithmetic raises `nonfinite_result()`. Any failing
lane rejects the operation. Finite underflow follows Float64.

Run `pixi run test-mixed-jet` and `pixi run example-mixed-jet`.
The [tests](../tests/test_mixed_jet.mojo) check basis vectors,
all pair indices including dimension 16, arbitrary packed entries,
ordinary array literals, ownership, the one-dimensional Taylor
restriction and failure of individual lanes.

## E286 · Product and quotient

For mixed jets a and b of the same specialization, use `a*b` and
`a/b`. Both return fresh jets in O(d²) work and space. Require a
nonzero denominator in each lane. Either signed zero raises
`DifferentiationError.domain_error()` before arithmetic. A
nonfinite result raises `nonfinite_result()`. Finite inputs can
overflow before cancellation.

For z = ab, differentiating once gives zᵢ = aᵢb + abᵢ. Applying
the same rule again gives

    zᵢⱼ = aᵢⱼb + abᵢⱼ + aᵢbⱼ + aⱼbᵢ.

This counts both cross terms when i = j as required for actual
second derivatives. For division solve zb = a in increasing order
of derivative degree. Compute the value first, then each zᵢ before
the corresponding packed second row, so zⱼ is available for j ≤ i.

    zᵢ  = (aᵢ − zbᵢ) / b
    zᵢⱼ = (aᵢⱼ − zbᵢⱼ − zᵢbⱼ − zⱼbᵢ) / b

This formulation can evaluate x/x for a tiny nonzero coordinate
even when 1/x would overflow.

Run `pixi run test-mixed-product` and `pixi run example-mixed-product`.
The [tests](../tests/test_mixed_product.mojo) use a three-variable
cubic, a rational function, arbitrary prior curvature and a Taylor
expansion along 81 directions through a two-variable expression.
They also cover zero denominators and derivative overflow with
finite primal results.

## E287 · Composition

For a smooth scalar function f and jet x, `x.compose[Rule]()`
calls `Rule.evaluate[width](x.value())` once. Implement
`UnarySecondDerivative` with a pure static method returning the
value f(x), slope s and second derivative c in independent
Float64 vectors. Validate the differentiable domain in the rule
and raise a `DifferentiationError` on failure. All three returned
vectors must be finite even for zero input directions. The
ordinary chain rule applied twice gives

    zᵢ  = s xᵢ
    zᵢⱼ = s xᵢⱼ + c xᵢ xⱼ.

The same recurrence powers `exp()`, `sin()`, `cos()` and
`sincos()`. The last returns two owned jets from one sine and
one cosine evaluation. Use radians. `log()` and `sqrt()` require
strictly positive inputs even for a constant. For natural log
use xzᵢ = xᵢ and xzᵢⱼ = xᵢⱼ − zᵢxⱼ. For square root
use 2zzᵢ = xᵢ and 2zzᵢⱼ = xᵢⱼ − 2zᵢzⱼ. These formulas follow
by differentiation and avoid forming the local second derivative
in isolation. A tiny argument with proportionally tiny seeds can
have finite propagated derivatives.

Each operation returns an independent result with O(d²) work and
space beyond the primitive evaluation. Domain errors propagate.
Nonfinite outputs or derivatives raise `nonfinite_result()`.
The formulas use ordinary lane arithmetic. Products can underflow
or overflow before a later rescaling.

Run `pixi run test-mixed-composition` and
`pixi run example-mixed-composition`. The
[tests](../tests/test_mixed_composition.mojo) compare with pinned
stdlib elementary functions and analytic derivatives, a quartic
policy, 81 Taylor directions and a subnormal input of 1e−310.
The example supplies a cubic.
