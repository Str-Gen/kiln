# E035 · Monic polynomial GCD

[Example](../../examples/polynomial_gcd.mojo) · [Tests](../../tests/test_polynomial_gcd.mojo) ·
[Implementation](../../src/datastructures/polynomial.mojo) · [Benchmark](../../benchmarks/polynomial_gcd.mojo)

`polynomial_gcd(a, b)` accepts [polynomials](polynomial.md) over the
same [exact field](polynomial-divmod.md). It borrows both inputs and
returns an independent result. The GCD of two zeros is zero. With one
nonzero input it returns that polynomial divided by its leading coefficient.
Otherwise it returns the unique monic greatest common divisor. In
particular, coprime inputs give the constant one.

Copy both operands once and reduce the longer one modulo the shorter.
The [division loop](polynomial-divmod.md#long-division) specializes at
compile time to omit quotient storage. Replacing (a,b) by (b,a mod b)
preserves every common divisor because a = qb + r. The degree of each
nonzero remainder decreases strictly, so Euclid terminates. The last
nonzero polynomial generates the common divisors. One inversion and a
coefficient pass fix its leading coefficient to one. Any failed field
operation raises without input mutation. See CLRS, fourth edition,
chapter 31 for the Euclidean invariant.

For input lengths n ≥ m > 0, the degree drops telescope. The sum of
the numbers of offsets is at most n plus the number of divisions,
which is at most m. Each offset processes at most m coefficients. Thus
the worst-case bound including copies and zero cases is O(nm+n+m+1)
field operations and O(n+m+1) owned space. The two buffers swap roles
at every step.

Native tests enumerate all products of a monic polynomial and a short
cofactor over the three-element field. The largest common monic divisor
from those sets checks all 729 pairs of length at most three without
calling the division algorithm. Separate factored fixtures test a larger
field. The pinned Mojo polynomial helper provides evaluation only.
The [Boost.Math comparison](../references.md#polynomial-panels) uses its
internal Euclidean routine with a field adapter and monic normalization.
The public integer-content and floating-point GCD overloads have different
domains.
