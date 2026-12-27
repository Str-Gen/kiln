# Distributions on a finite interval

Use the [continuous distribution interface](positive-distributions.md#the-shared-interface)
for `pdf`, `cdf`, `survival`, paired `tails` and both `quantile` and
`inverse_survival`. Batches of densities, tail pairs or either inverse
accept widths 1, 2, 4 and 8. They borrow their input and return an
ordered, independent list. Constructors own their parameters. Copies
are independent and occupy constant space.

| Law | Support and density | Example |
|---|---|---|
| `UniformDistribution(lower=0, upper=1)` | Constant density including both endpoints | [Time interval](../examples/uniform_distribution.mojo) |
| `TriangularDistribution(lower=-1, mode=0, upper=1)` | Linear up to the peak, linear down. An endpoint mode has the full peak density. | [Planning threshold](../examples/triangular_distribution.mojo) |
| `ArcsineDistribution(lower=0, upper=1)` | Inverse square root of the product of endpoint distances, divided by π. Infinite at both ends. | [Oscillation](../examples/arcsine_distribution.mojo) |
| `BetaDistribution(alpha=1, beta=1)` | Unit interval, density proportional to x^(α−1) (1−x)^(β−1) | [Equal-tail interval](../examples/beta_distribution.mojo) |

For beta the density at zero is infinite for α below one, β when α is
one and zero for α above one. Swap α and β at the right endpoint.
For all four laws the density vanishes outside the closed interval.
The lower quantile gives the lower endpoint at 0 and the upper at 1.
The inverse survivor reverses these limits.

## Validation

Supply finite endpoints in increasing order (`invalid_bounds`).
The triangular constructor then checks that the finite mode lies
between them, inclusively (`invalid_mode`). Beta shapes must both be
positive and finite (`invalid_shape`). Pass a finite observation, or a
finite probability in [0,1] for either inverse. The interface raises
`DistributionError.nonfinite_argument` or `.invalid_probability` on bad
input. A density can overflow to positive infinity. An inverse can
round to an endpoint for an interior probability.

## Cost and numerical behavior

Uniform, triangular and arcsine scalar queries take constant work.
Use half distances if subtracting finite endpoints would overflow.
Uniform evaluates both endpoint distances independently. Triangular
integrates the small triangle and the opposite trapezoid separately.
In the inverse, form the product of the square roots of the width and
the side length before scaling by the square root of a probability.
When the result approaches the far endpoint, rationalize the difference
to preserve a small supplied tail. Arcsine uses `atan2` of square roots
of distances for the nearer tail and squares a sine with scaling for
the inverse. The square of a tiny sine can underflow even if the final
answer is representable.

Beta caches its normalization and evaluates the log density using the
same near-mean correction as the incomplete beta. A tail evaluation
uses at most 256 series steps, 8,192 continued-fraction steps or fixed
work for the large-shape rule. The inverse brackets in floating-point
order for at most 512 updates. A failure raises
`DistributionError.convergence_failure`. All scalar paths use constant
scratch. For n inputs allow n results and up to ceil(n/width) kernel
calls. Lanes that converge early can wait for the slowest lane.

See [accuracy and timing](e-series/review-wave27.md) for the numerical
scope and cases that require high precision in the reference.
