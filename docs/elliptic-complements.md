# Symmetric second kind and elliptic complements

[Symmetric integrals](carlson.md) · [Legendre integrals](elliptic-integrals.md)

Use binary64 scalars or append `_many[width]` and pass one immutable
span per argument. The batch default is width one. Widths 1, 2, 4
and 8 include unaligned inputs and short tails. Padding repeats the
first live tuple of the final partial group. Results form a new
owned list in input order, empty on empty input. No call mutates
or retains an input or invalidates any view.

`SpecialFunctionError.length_mismatch()` precedes point validation.
For the first failing tuple, report its zero-based index (zero for a
scalar). Check nonfinite inputs (`nonfinite_argument`) before
`domain` or `pole`. No partial list escapes. Use
`--fp-mode contract=off` as in the tests. The pinned standard library
provides elementary scalar and SIMD functions. Kiln adds the
elliptic functions, their domains and ordered checks. Each scalar
has bounded cost at fixed precision and O(1) space. For n tuples
allow O(1+n) time, O(width) scratch and O(n) output storage.

## Carlson RG

[`ellint_rg(x, y, z)`](../examples/ellint_rg.mojo) accepts finite
nonnegative arguments including any number of zeros. The all-zero
value is positive zero. RG is the mean of
√(x u² + y v² + z w²) over the unit sphere. Equivalently, writing
D(t) = √((t+x)(t+y)(t+z)), integrate

    t (x/(t+x) + y/(t+y) + z/(t+z)) / (4 D(t))

from zero to infinity. The spherical mean gives permutation
symmetry, homogeneity of degree 1/2, RG(x,x,x) = √x and
RG(x,0,0) = √x/2. Twice RG(0,1−k²,1) equals the complete
second-kind Legendre integral.

Sort the coordinates and divide by their maximum M, handling
M = 0 separately. Denote the normalized values by a ≤ b ≤ 1.
Setting any coordinates below 2⁻¹²⁰ to zero changes the pointwise
norm by at most 2⁻⁶⁰ by the triangle inequality. The normalized
average is at least 1/2. This also covers a ratio that underflows.
With b below that threshold return √M/2. Otherwise use

    2 RG(a,b,1) = b RF(a,1,b) + (b−a)(1−b) RD(a,1,b)/3 + √(a/b).

The median as distinguished argument gives three nonnegative
terms. A compile-time RD specialization accumulates the correction
and evaluates both terminal series after a single duplication loop.
RF is invariant under that step. The spread quarters on each
iteration and the smallest coordinate becomes positive after one
step. With b ≥ 2⁻¹²⁰ the first shifted minimum is at least 2⁻⁶²,
so the relative spread stops within 40 steps of the 704-step limit.
Rescale by √M. The exact result is between √M/2 and √M even when
raw products or reciprocal powers would overflow.

## Legendre D

[`ellint_d(k, phi)`](../examples/ellint_d.mojo) integrates
sin²(t)/√(1−k² sin²(t)) from zero to phi radians, using the
modulus k. `ellint_d(k)` takes the complete quarter. The integral
is even in k and odd in phi, with signed zero for zero angles and
underflow. As in the other Legendre functions the binary64 constant
π/2 denotes the complete quarter, with the corresponding sign for
−π/2. For k = 0 the complete value is π/4 and the incomplete value
is (phi−sin(phi)cos(phi))/2.

Both inputs must be finite. For |k| < 1 all real angles are
admissible. For |k| = 1 reaching the first complete quarter is a
pole, including a complete call. For |k| > 1 only arcs through the
first turning point, |phi| ≤ asin(1/|k|), are real. Reject longer
arcs and the complete call with `domain`. Excessive magnitude on
long arcs raises `overflow`.

On a first-quadrant arc let s and c denote the sine and cosine.
Substituting sin(t) = s/√(1+u) gives

    D(k,phi) = s³ RD(c², 1−k²s², 1) / 3.

For |k| ≤ 1 form the middle argument as c²+(1−|k|)(1+|k|)s².
Above one, reuse the two-term sine and product for the turning-point
test. Multiply s² by s(RD/3) last so representable tiny arcs survive.
This avoids cancellation in (F−E)/k² and division by zero at k = 0.
At |k| = 1 one can check principal values against
asinh(tan(phi))−sin(phi).

Reflect longer arcs into a signed residual plus an even number of
complete quarters using the [Legendre reduction](elliptic-integrals.md).
For |phi| ≥ 2⁴⁶ use the mean slope D(k)/(π/2) times phi. The
positive periodic integrand bounds the omitted absolute correction
by a complete quarter. This keeps work independent of the number
of periods.
