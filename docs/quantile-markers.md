# Streaming quantiles and cumulative distributions

Use one marker grid for several probabilities when storing the whole
stream would cost too much. A joint estimate can differ from running
one [five-marker estimator](../src/datastructures/p_square_quantile.mojo)
per probability. The neighboring markers change the interpolation.

```mojo
from datastructures import PSquareQuantiles

var p: List[Float64] = [0.25, 0.5, 0.75]
var q = PSquareQuantiles(p)
for i in range(1, 102):
    q.update(Float64(i))
print(q.estimate(1))
```

| Stream | Initialization | Query | Example and checks |
|---|---|---|---|
| `PSquareQuantiles(p)` | 2r + 3 rows for r probabilities | `estimate(i)` | [Example](../examples/p_square_quantiles.mojo) · [Tests](../tests/test_p_square_quantiles.mojo) |
| `WeightedPSquareQuantiles(p)` with one number | 5 positive-weight rows | `estimate()` | [Example](../examples/weighted_p_square.mojo) · [Tests](../tests/test_weighted_p_square.mojo) |
| `WeightedPSquareQuantiles(p)` with a list | 2r + 3 positive-weight rows | `estimate(i)` | [Example](../examples/weighted_quantiles.mojo) · [Tests](../tests/test_weighted_quantiles.mojo) |
| `PSquareCDF(cells)` | cells + 1 rows | `point(i)` | [Example](../examples/p_square_cdf.mojo) · [Tests](../tests/test_p_square_cdf.mojo) |

Run `pixi run test-weighted-quantiles` or `pixi run example-p-square-cdf`.
The [source](../src/datastructures/quantile_markers.mojo) uses
`Float64` throughout. A width of 1, 2, 4 or 8 represents independent
columns updated at the same time. A weighted row uses one weight for
all columns. A copy has its own stream. Reset keeps the configuration.

## Read the estimates

Probabilities must be finite, strictly increasing and strictly inside
(0, 1). The stream copies them. `len(q)` counts requested probabilities,
`probability(i)` recovers one, and `estimate(i)` returns its marker
height. Both default to index zero. With one probability the positions
target the minimum, halfway to p, p itself, halfway to 1 and the maximum.

For a CDF choose at least one cell. `len(q)` counts boundary points.
`point(i)` returns a height and its current rank divided by `count()`.
The first ordinate is 1/n and the last is 1. Several points may have
the same height. A point describes a marker, so a tied observation can
have an empirical cumulative fraction above that marker's ordinate.

Use `ready()` before querying heights. Initialization sorts the first
rows in each column. Equal heights retain their input order. The
first estimate uses the actual height of its assigned order statistic,
even if the target probability is very small or very large.

## Weight and error policy

Call `update(row)` or `update(row, weight)`. Validate finite input first,
even for a zero weight. A zero weight leaves the stream unchanged.
`count()` counts accepted rows and `total_weight()` gives accumulated
positive mass. Each interior marker moves by at most one unit per
observation. Multiplying weights by a constant or expanding a weighted
row into copies can change the estimate.

Failures raise `StatisticsError` and leave observable state unchanged.
Invalid probabilities or indices raise `invalid_probability`. Invalid
CDF sizes raise `invalid_window`. An early query raises
`insufficient_samples`. Update errors include `nonfinite_input`,
`invalid_weight` for a negative weight, `count_overflow` beyond 2⁵³
rows and `arithmetic_overflow` for a total above 2⁵³, a lost positive
increment or coincident cumulative ranks.

For m markers and w columns, initialization, reset and each update use
O(mw) time or less, with O(mw) retained space. An estimate copies O(w)
scalars. Updates allocate no new buffers. Estimates depend on input
order and have no worst-case rank guarantee. There is no merge method.
See the [comparison and timings](e-series/review-wave49.md).
