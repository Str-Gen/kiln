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

## Recursive halves

`PrimePolynomialField` switches to the half-gcd method while the shorter
polynomial has at least 6,000 terms. The leading half of the terms fixes
the first half of Euclid's quotients. A recursive call returns them as
one matrix of polynomials with determinant 1 or −1. Applying the matrix
to the full operands takes a few products. One division and a second
recursive call then bring the shorter operand below half the degree.

The degrees show that the omitted terms cannot matter. If the leading
parts have been reduced to degree e or more, the matrix entries have
degree at most d−e, where d is the starting degree. Their products with
the omitted terms stay below the reduced leading terms.

Write M(m) = O(m log m) for the time to multiply m by m terms by
[transforms](polynomial.md). Each level halves the degree and uses O(1)
products and one division, so one half-gcd takes O(M(m) log m). The degree
halves after each, and the costs form a geometric sum. With the first
division of a longer operand the bound is O(n/m · M(m) + M(m) log m) time
and O(n+m+1) space. The result is the same monic polynomial.

A custom field keeps Euclid's algorithm unless it overrides `gcd_cutoff`,
under the conditions given for [division](polynomial-divmod.md).

Native tests enumerate all products of a monic polynomial and a short
cofactor over the three-element field. The largest common monic divisor
from those sets checks all 729 pairs of length at most three without
calling the division algorithm. Separate factored fixtures test a larger
field. A test field that always uses recursive halves must agree with
Euclid's algorithm on every pair, including runs of high-degree quotients.
The pinned Mojo polynomial helper provides evaluation only.
The [Boost.Math comparison](../references.md#polynomial-panels) uses its
internal Euclidean routine with a field adapter and monic normalization.
The public integer-content and floating-point GCD overloads have different
domains.
