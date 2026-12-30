# Real intervals

Use [`RealInterval`](../examples/real_interval.mojo) to enclose a
finite real quantity. Each value owns two `Float64` bounds. A finite
bound is included. An infinite bound indicates an unbounded direction.
No infinity or NaN is a member. Copies and operations on individual
intervals take constant time and space. There is no borrowed storage.

| Expression | Result |
|---|---|
| `RealInterval()` | Empty set, with `lower()` = +∞ and `upper()` = −∞ |
| `RealInterval(x)` | A finite point, empty for either infinity or NaN |
| `RealInterval(a, b)` | Finite reals from a through b, empty for reversed or NaN bounds and infinite singletons |
| `RealInterval.whole()` | All real numbers |
| `x.contains(t)`, `x.is_empty()` | Membership and emptiness |
| `x.is_subset(y)`, `x.overlaps(y)` | Inclusion and nonempty intersection |
| `x.intersection(y)`, `x.hull(y)` | Common points and smallest connected enclosure of both sets |

Equality compares sets. Signed zeros denote the same point. An empty
set is a subset of any interval. Kiln's `IntervalSet` serves a separate
purpose, storing multiple half-open ranges.

## Arithmetic and disconnected results

Use binary64 nearest-even with gradual underflow, no reassociation
and `--fp-mode contract=off`. The [arithmetic](../examples/interval_arithmetic.mojo)
rounds lower bounds down and upper bounds up without changing the
thread's rounding mode. Finite overflow can give one finite bound
and one infinite limit. For example, twice the largest finite positive
value lies in [max_finite, +∞). Adding, subtracting or multiplying
with an empty interval returns empty. Zero times any nonempty
interval is zero.

[Division](../examples/interval_division.mojo) considers all nonzero
divisors. `x.split_divide(y)` returns up to two intervals in increasing
order, placing unused empty components last. If the rounded pieces
meet, they merge. The operator `x / y` returns their hull. A divisor
containing only zero gives two empty components. Dividing [1, 2]
by [−2, 4] gives (−∞, −1/2] and [1/4, +∞), whose hull is the whole
line. Use the split form to keep the gap.

`x.sqrt()` restricts the domain to nonnegative points first.
`x.absolute()` encloses absolute values. `x.square()` uses the same
point twice. For x = [−1, 1], `x.square()` gives [0, 1] while
`x * x` considers independent choices and gives [−1, 1].

For `interval_exp`, `interval_log`, `interval_sin` and `interval_cos`,
see [elementary functions](interval-elementary.md). These return
closed enclosures using the same domain and empty-set conventions.

## Decisions and polynomials

Choose `lt`, `le`, `eq`, `ne`, `ge` or `gt` from `IntervalRelation`.
For two nonempty operands, `x.certainly[IntervalRelation.lt](y)`
requires every point of x to be strictly below every point of y.
`x.possibly[IntervalRelation.lt](y)` needs just one such pair.
Both queries return false when either operand is empty. Certain
pointwise equality requires two equal singletons. Possible equality
is equivalent to overlap.

[`interval_horner(c, x)`](../examples/interval_horner.mojo) reads
interval coefficients in increasing degree. It encloses the
polynomial by repeated interval multiplication and addition. Each
step treats x independently, which can widen the range. Empty x or
any empty coefficient gives empty. For a nonempty argument, zero
coefficients give the constant zero polynomial. With n coefficients
the call takes O(n+1) time and constant work space.

`interval_horner_many[w](c, xs)` borrows both spans and owns the
returned list. For m arguments it uses O(m(n+1)+1) time, O(w) work
space and O(m+1) result space. Widths 1, 2, 4 and 8 are supported,
defaulting to the target `Float64` width capped at eight. Width one
is scalar. Complete groups can retry scalar arithmetic for tiny
products, overflow, unbounded terms or empty boxes. See the [rounding
checks, Boost discrepancies and timing](f-series/review-wave22.md).
