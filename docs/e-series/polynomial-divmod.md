# E034 · Polynomial quotient and remainder

[Example](../../examples/polynomial_divmod.mojo) · [Tests](../../tests/test_polynomial_divmod.mojo) ·
[Implementation](../../src/datastructures/polynomial.mojo) · [Benchmark](../../benchmarks/polynomial_divmod.mojo)

`polynomial_divmod(f, g)` returns two independent [polynomials](polynomial.md)
q and r satisfying **f = qg + r** and **degree(r) < degree(g)**. Both inputs
use the same exact `PolynomialField` and are borrowed unchanged. A zero
divisor raises. If f is shorter than g, the result is zero and a copy of f,
including when f is zero. Division by a nonzero constant leaves zero
remainder.

For example, over the field of seven elements, dividing x² + 2x + 3 by
x + 1 gives x + 1 with remainder 2.

## Exact coefficients

`PolynomialField` extends the ring policy with `one` and exact `divide`.
Every nonzero element must have a multiplicative inverse. Checked integers
and rounded Float64 do not satisfy this contract. The tests also supply a
custom signed representation modulo five.

`PrimePolynomialField[p]` checks at compile time that p is a prime between
2 and 4,294,967,291 inclusive. After checking 2, trial division need only
consider odd divisors through √p. The check applies even to the empty
polynomial. `normalize` maps any UInt64 to its residue, as does polynomial
construction. When invoking policy arithmetic directly, supply normalized
operands in [0,p). The bound on p keeps every product below 2⁶⁴. Addition,
subtraction, multiplication and zero testing take O(1). Division rejects
zero and uses at most O(log p) modular products. Fermat's little theorem
gives the inverse b^(p−2) for nonzero b.

## Long division

Copy f to the remainder buffer. Invert the leading coefficient of g once.
At offset k, all terms above degree(g)+k have already been cancelled.
Multiplying the current leading entry by that inverse gives the unique
coefficient qₖ that cancels it. Subtract qₖxᵏg and check that the entry
vanished. A broken policy that fails this check raises. The offset then
decreases, preserving the identity and the zero suffix. Once k reaches
zero and its term is processed, only degrees below degree(g) can remain.
The difference of two possible quotients times g cannot equal a nonzero
polynomial of smaller degree, proving uniqueness.

For n dividend and m divisor coefficients with n ≥ m > 0, each of n−m+1
offsets touches at most m coefficients. The bound is O((n−m+1)m) field
operations, including one inversion, and O(n) owned space for the two
buffers. A shorter dividend costs O(n+1) time and space. Result capacity
may exceed the final logical length. See CLRS, fourth edition, chapters
30 and 31 for polynomials and modular arithmetic.

No equivalent field division was identified in the pinned Mojo math
package. The native suite reconstructs every coefficient for all 81
dividends of length at most four and all 26 nonzero divisors of length
at most three modulo three. It uses direct integer arithmetic for this
check. The [Boost comparison](../references.md#polynomial-panels) uses
its field path with custom residues. Integral pseudo-division has a
different identity and is outside this API.
