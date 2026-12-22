# Probability distributions

Use the [native API](../src/datastructures/distributions.mojo) through
`pixi run example-distributions`. Run `pixi run test-distributions`
for the [independent checks](../tests/test_distributions.mojo).
Use Float64 with round-to-nearest-even, gradual underflow and
`--fp-mode contract=off` without reassociation. `cdf(x)` means
P(X ≤ x), `survival(x)` means P(X > x), and `tails(x)` where
provided returns both in that order. `DistributionError` reports
parameter or argument failures. Valid queries do not mutate a law
or retain references. The pinned stdlib supplies math primitives.
No corresponding distribution types were found in it.

The [driver](../benchmarks/distributions.mojo) follows the
[offline package procedure](horizon.md#verification-method).
The tables give median nanoseconds per operation (MAD) over seven
measurements after two warmup batches on CPU 3. Prepare the input
outside timing, check each result and cycle the queries. Keep each
probability y and consume round(65536y) plus an indicator for a
normal, nonzero result. Compare full precision separately using the
[probability protocol](references.md#c33--normal-tails). Observed
errors on finite grids describe those fixtures. The analytic
truncation bounds below exclude floating-point roundoff.

## C33 · Normal tails

`NormalDistribution(mean=0, scale=1)` checks the finite mean first
and requires a positive finite standard deviation. Construction,
copies and finite-argument queries take O(1) time and storage, with
two parameters and no allocation. Divide the difference by scale.
If subtraction overflows, the operands must have opposite signs.
Dividing before subtracting then avoids intermediate overflow when
the standardized difference is representable. Any remaining overflow
saturates the tails.

By symmetry the small side at distance z from the mean in standard
deviations is Q(z) = erfc(z/√2)/2. Compute it directly and subtract
from one only for the larger side. At z=9 that side already rounds
to one, with a nonzero complement. Use the pinned scalar `std.math.erfc`
below 37.5. Above that point halving an already rounded subnormal
can lose the last bit. Repeated integration by parts gives, for
r=1/z² and standard density φ,

    Q(z) = φ(z)/z × (1 − r + 3r² − 15r³ + 105r⁴ − 945r⁵ + 10395r⁶ + R).

Each remainder is a signed integral against a positive density
times an inverse power. The next step bounds |R| by 135135r⁷,
below 1.25×10⁻¹⁷ here. Evaluate the polynomial by fused multiply-add.
Split exp(−z²/2) into two normal factors exp(−z²/4), recovering the
square residual with a fused operation and applying its first-order
exponential correction. Only the last product enters the subnormal
range. For z≥39, φ(z)/z is below half a subnormal step, so return
zero. This also avoids the pinned scalar exp cutoff on very negative
arguments. Standardization and transcendental rounding matter most
far from the mean because the logarithmic derivative grows like z.

### Independent integration

Transform t=z+u/(1+z) in the defining integral. For b=1+z, integrate
g(u)=exp(−zu/b−u²/(2b²)) on [0,40], then scale by φ(z)/b.
Convexity of the negative log bounds the omitted integral by
g(40)b/(z+40/b) ≤ 2 exp(−39.5). With v=u/b, bound |g⁽⁴⁾| by

    ((1+v)⁴ + 6(1+v)² + 3) exp(−v²/2) ≤ 50.

Indeed (1+v)⁴ ≤ 8(1+v⁴), (1+v)² ≤ 2(1+v²), and the maxima
of v² and v⁴ times the exponential are 2/e and 16/e². Thus the
composite Simpson bound before scaling is 40h⁴×50/180, with
h=40/131072. Sum with a correction term and split the final
exponential to avoid premature underflow. Check 21 distances
through 39 with a 5×10⁻¹³ relative budget plus two subnormal
steps, allowing for quadrature and arithmetic. A further 35
points in [38.460,38.494] at spacing 0.001 use 32,768 panels
and require the same last bit. That regression first exposed the
rounding problem. Check symmetry, monotonicity on a 1/64 grid,
rescaling, extremes and `std.math.erf` centrally and `erfc`
on both sides.

### Measurements

Against the widened [Boost reference](references.md#c33--normal-tails)
both CPUs gave maximum absolute error below 1.12×10⁻¹⁶ and residual
relative error below 2.57×10⁻¹³ across 145,738 outputs. All 3,499
references within 20 subnormal steps of zero matched exactly.
The table reports n=16,384. The stdlib column uses the direct formula
and therefore permits double rounding at the smallest tails.

| Host and standardized query | Checked | Direct erfc | Boost |
|---|---:|---:|---:|
| Intel CDF [−2,2) | 29.7 (0.018) | 28.6 (0.10) | 17 (0.049) |
| Intel survival [−2,2) | 30.4 (0.36) | 26.6 (0.027) | 16.3 (0.10) |
| Intel survival [5,13) | 28.9 (0.40) | 24.6 (0.0052) | 19.5 (0.087) |
| Intel survival [35,39) | 45.9 (0.28) | 53.8 (0.023) | 77.5 (0.82) |
| AMD CDF [−2,2) | 32.5 (0.084) | 28.3 (0.057) | 14.5 (0.11) |
| AMD survival [−2,2) | 32.2 (0.051) | 28.2 (0.029) | 14.2 (0.17) |
| AMD survival [5,13) | 31.9 (0.22) | 28.2 (0.067) | 22.4 (0.018) |
| AMD survival [35,39) | 35.5 (0.035) | 42.3 (0.014) | 35.5 (0.083) |

Direct erfc and Boost were faster centrally. The extreme-tail
correction addressed a correctness issue and helped the far-tail
batch compared with direct erfc on these hosts.
