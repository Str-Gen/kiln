# Distributions for classical inference

These four [continuous distributions](positive-distributions.md#the-shared-interface)
give densities, both tails and inverses. For example, use the survivor
of Student's t at abs(t) and double it for the two-sided probability.
Pass half the desired two-sided probability to `inverse_survival` to
recover the positive critical value.

| Constructor | Definition | Example |
|---|---|---|
| `ChiSquaredDistribution(df)` | A gamma variable with shape df/2 and scale 2 | [Squared normals](../examples/chi_squared_distribution.mojo) |
| `StudentsTDistribution(df)` | Standard normal divided by √(X/df) | [Two tails](../examples/students_t_distribution.mojo) |
| `FisherFDistribution(df1, df2)` | (X₁/df1)/(X₂/df2) | [Ratio](../examples/fisher_f_distribution.mojo) |
| `InverseChiSquaredDistribution(df=1)` | 1/X | [Reciprocal](../examples/inverse_chi_squared_distribution.mojo) |
| `InverseChiSquaredDistribution(df, scale)` | df × scale / X | [Scaled reciprocal](../examples/inverse_chi_squared_distribution.mojo) |

X is chi-squared with the corresponding degrees of freedom. Variables
in each ratio are independent. In particular, passing a scale of one
changes the unscaled reciprocal by a factor of df. Each instance owns
its parameters and precomputed constants. Degrees may be fractional.
They must be finite and positive and their halves must round above
zero. Construction checks them in order (`invalid_degrees`) before
checking a supplied scale for finite positivity (`invalid_scale`).

## Support and endpoints

At every finite observation x, `pdf` returns the density and `tails`
returns (P[X ≤ x], P[X > x]). Use `cdf` or `survival` separately when
only one answer is needed. The t law has full real support. The
positive laws have zero density and zero lower probability for x < 0.
At zero, inverse chi-squared has zero density. Chi-squared and F have
infinite density below two degrees, zero above two and respectively
1/2 and 1 at two. Use the numerator degrees for this F comparison.

`quantile` maps [0,1] to the support, with +∞ at one and −∞ for t or
zero for the other laws at zero. `inverse_survival` reverses these
limits. Pass a small tail directly. Subtraction from one can lose
the whole probability. Even interior quantiles can overflow or
underflow `Float64`. Extreme shape or scale can also concentrate
many quantiles on the same representable value.

## Stable transformations

The t law uses the standard Cauchy at one degree. At df ≥ 10¹⁸
it approximates the law by a standard normal. Otherwise twice the
smaller tail is the regularized beta with shapes df/2 and 1/2
at odds df/x². F uses shapes df1/2 and df2/2 at odds df1 × x / df2.
The implementation takes logarithms before forming these odds,
evaluates on the nearer side of the unit interval and keeps both
coordinates during inversion. Near the endpoint it can recover the
log coordinate from the leading beta integral term. This shortcut
requires a negligible correction from the opposite shape.

For the reciprocal, swap the gamma tails and reverse the inverse.
Use direct division where possible, recovering the logarithm of
a tiny gamma coordinate where needed. Near the center of a
concentrated law, first compute the displacement in the original
coordinate, such as (scale−x)/x. Forming a rounded ratio before
subtracting one can erase significant digits of the displacement.

Scalar calls take bounded work and constant space. Batch calls
`pdf_many[w]`, `tails_many[w]` and `quantile_many[w, upper]` take
O(n+1) time and return O(n+1) independently owned output. Widths
are 1, 2, 4 and 8. Input validation follows observation order.
The gamma and beta solvers report `convergence_failure` if their
iteration limits are exhausted. See [measurements and numerical
checks](e-series/review-wave29.md).
