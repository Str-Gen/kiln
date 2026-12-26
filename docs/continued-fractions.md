# Continued fractions

[Generalized evaluation](../src/datastructures/series.mojo) ·
[Exact rationals](../src/datastructures/convergents.mojo) ·
[Examples](../examples/continued_fraction.mojo) and [convergents](../examples/convergents.mojo) ·
[Tests](../tests/test_continued_fraction.mojo) and [integer tests](../tests/test_convergents.mojo)

## Generalized coefficients

Supply a callback mapping a zero-based index to a pair of finite Float64
values (aᵢ, bᵢ). Each call requests one new pair. Both operations borrow
the callback, visit indices once in order and return an owned
[SeriesResult](series-summation.md#results-and-stopping). Caller state
changes inside the callback are visible even on failure.

- `continued_fraction_b(coefficient, max_terms)` evaluates
  b₀ + a₁/(b₁ + a₂/(b₂ + …)). It checks that a₀ is finite and otherwise
  ignores a₀.
- `continued_fraction_a(coefficient, max_terms)` evaluates
  a₀/(b₀ + a₁/(b₁ + …)). It follows convergents of this expression
  directly. This matters when an intermediate b-convergent is zero.

Both accept a positive budget, a relative tolerance (default 10⁻¹⁴)
and an absolute tolerance (default zero). Both tolerances must be finite
and nonnegative. Setting both to zero evaluates exactly the requested
truncation unless a typed error intervenes. Otherwise the first pair of
adjacent usable estimates v and w with finite |w−v| at most
absolute + relative × |w| stops the evaluation. The indicator is the
last absolute change or positive infinity when no such adjacent pair
is available. A zero denominator or unrepresentable ratio breaks
adjacency. The recurrence can still recover on a later step.
A small change is a heuristic. Fractions with rare large jumps can
stop prematurely. Use a fixed budget when the truncation itself matters.

## Recurrence and range

The algorithm maintains a numerator and denominator pair uᵢ. For the
b form let u₋₁ = (1, 0), u₀ = (b₀, 1). For the a form let
u₋₁ = (0, 1), u₀ = (a₀, b₀). In either case

    uᵢ = bᵢ uᵢ₋₁ + aᵢ uᵢ₋₂

This follows by composing the linear fractional maps from the outside
in. Appending a pair replaces the current column by the linear
combination above and carries the old column forward. Equivalently,
substituting any finite inner tail into the last denominator and
clearing it yields the same two columns. This loop invariant is the
inductive argument of CLRS, fourth edition, chapter 2. Width one
evaluates the coordinates separately. Width two uses them as SIMD
lanes. A single fraction has exactly two independent coordinates.

A common power of two applied to the two live pairs preserves their
ratios in exact arithmetic. Normalize when their largest magnitude is
outside [10⁻¹⁴⁰, 10¹⁴⁰] or a new coefficient exceeds 10¹⁴⁰ in magnitude.
For a normal peak the scaled peak lies in [1/4, 1/2). The top
exponents can require a subnormal scale. A nonzero component lost
entirely in scaling or a nonfinite updated component raises
`SeriesError.arithmetic_range(i)`. An all-zero pair or a final
zero denominator raises `singular_fraction(i)`. A final ratio
that overflows or rounds a nonzero numerator to zero raises
`arithmetic_range(i)`. Normal rounding, underflow of individual
products and cancellation can still impair accuracy. This is a
binary64 estimator.

Input and recurrence checks run at every visited index. A fixed
truncation computes ratios only for its last two pairs. The algorithm
takes O(k) constant-cost steps for k consumed pairs and O(1) scratch,
plus callback costs. No history is allocated.

## Exact rational inputs

`simple_convergents(numerator, denominator, max_terms)` takes two Int64
values and a positive Int budget. It returns an owned nonempty list
of `Convergent(coefficient, numerator, denominator)` records. The
first coefficient is a floor, so 7/−3 begins with −3. Subsequent
coefficients are positive. Exact termination gives the short
canonical expansion, with last coefficient greater than one whenever
there is more than one term. A truncated prefix may end in one.
For 355/113 the records are 3/1, 22/7 and 355/113 with coefficients
3, 7 and 16.

Use the Euclidean algorithm (CLRS, fourth edition, chapter 31). Divide
unsigned magnitudes so that 2⁶³ is available for Int64.min. For the
first negative quotient with a nonzero remainder r, round the magnitude
up and replace r by |denominator|−r. All following divisions have
nonnegative operands and strictly decreasing nonzero remainders.
The work is O(k) for the returned prefix of length k, bounded by the
budget and the logarithmic Euclidean step count. The owned list takes
O(k) memory and the recurrence O(1) auxiliary space.

For a stream of known coefficients call `ConvergentBuilder[2]()` and
`push`. Width one is the scalar default. Initialize adjacent pairs
u₋₂ = (0, 1), u₋₁ = (1, 0) and update
uᵢ = coefficientᵢ × uᵢ₋₁ + uᵢ₋₂. The determinant of adjacent pairs
changes sign and retains magnitude one. Thus each fraction is reduced.
The denominator starts at one and remains positive. Signed 128-bit
intermediates cover a product of two Int64 values followed by one Int64
addition. Width two checks both new components together before committing.
Construction, `len`, copying and each push take constant time and space.
Copies evolve independently. A returned record never borrows the builder.

`ConvergentError` distinguishes `zero_denominator`, `invalid_budget`,
`invalid_coefficient` for a nonpositive later term, and `out_of_range`
for an emitted coefficient or component outside Int64. A failed push
preserves the count and both prior pairs. List production either returns
the requested prefix or raises. A successful prefix makes no promise
about the remaining terms.

The [reference panels](references.md#fraction-and-series-panels)
separate Boost's floating coefficient extraction from exact rational
division. The [wave report](e-series/review-wave11.md) covers both
domains.
