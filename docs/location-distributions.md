# Location and scale distributions

A [continuous law](positive-distributions.md#the-shared-interface) in
this group has support on the full real line. Use `z = (x−location)/scale`.
The density at x is the standardized density in the table divided by
scale. The location equals the median of each symmetric law. For a
nonzero skew shape, the median shifts away from the location.

| Constructor | Standardized density | Example |
|---|---|---|
| `LogisticDistribution(location=0, scale=1)` | t/(1+t)² with t = exp(−abs(z)) | [Log odds](../examples/logistic_distribution.mojo) |
| `LaplaceDistribution(location=0, scale=1)` | exp(−abs(z))/2 | [Double exponential](../examples/laplace_distribution.mojo) |
| `CauchyDistribution(location=0, scale=1)` | 1/(π(1+z²)) | [Heavy tails](../examples/cauchy_distribution.mojo) |
| `SkewNormalDistribution(location=0, scale=1, shape=0)` | 2φ(z)Φ(shape × z) with standard normal density φ and CDF Φ | [Asymmetric tails](../examples/skew_normal_distribution.mojo) |

Each constructor owns its checked `Float64` parameters. It reports
`invalid_location`, `invalid_scale` or `invalid_shape` in that order.
All must be finite. Scale must be strictly positive. Either sign of
shape is valid. Observations must be finite. Quantiles at 0 and 1 are
−∞ and +∞, respectively. Inverse survival reverses these limits.
Representable inputs can still produce densities or quantiles beyond
the finite range. Near the ends of the range, rounding can map several
probabilities to one result.

Call `pdf`, `tails`, `cdf`, `survival`, `quantile` or `inverse_survival`
on one observation. To query a batch, choose `pdf_many[w]`,
`tails_many[w]`, `quantile_many[w]` or `quantile_many[w, True]`.
Widths 1, 2, 4 and 8 borrow the input, check in input order and return
an independent list. Tails give lower then upper probability. For a
tiny upper probability, pass it directly to `inverse_survival`.

## Numerical choices

Logistic and Laplace compute the smaller tail with a nonpositive
exponent. For logistic quantiles near the median, `log1p` preserves
the displacement. Cauchy uses `atan2` of scale and absolute distance.
The density divides by their maximum before squaring. Its quantile
switches between a central tangent and a tail cotangent. Near
underflow, dividing scale by the tail probability first can retain a
finite answer even when a unit-scale cotangent would overflow.

A zero skew shape selects the normal law. Reflecting x and exchanging
tails handles a negative shape. For a positive shape a, set h = abs(z)
and v = ah. Write A for the lower probability at −h. With Q the normal
survivor, A = Q(h) − 2T(h,a) using [Owen's T](probability-kernels.md).
For v ≤ 1.5 and a > 1, use the reflected expression
2T(v,1/a) − Q(v) erf(h/√2). For larger v the subtraction can lose
the entire answer. Integrate the following positive function instead.

```text
A = exp(−(h²+v²)/2) × h/π × integral from 0 to infinity of
    exp(−u(v+u/2)) / (h² + (v+u)²) du
```

The angular substitution is u = ht−v in the omitted part of Owen's
integral. Apply the 32-point Gauss rule up to D satisfying vD+D²/2=44.
At positive h the survivor is 2Q(h)−A. The lower probability near zero
is erf(h/√2)+A. For the inverse, split the search at the exact location
probability atan2(1,a)/π and at 1/2. Solve the smaller log tail with
bracketed Newton steps and periodic bisection. Scale the left search
by max(1,a) to keep a useful bracket even at very large shapes.
Exhausting 80 updates reports `convergence_failure`.

Construction, copying and one query use bounded time and constant
space. Batches take O(n+1) time and O(n+1) output space. Inverse
lanes can take different numbers of updates. See the [measurements
and limits](e-series/review-wave28.md).
