# D50 · Exact polygon centroids

[Example](../../examples/polygon_centroid.mojo) · [Native checks](../../tests/test_polygon_centroid.mojo)

`polygon_centroid(ring)` borrows a simple integer polygon with
uniform density. The last edge to the first point is implicit.
An explicit closing point is also accepted. Use either orientation
and the [D49 coordinate bounds](signed_area.md). Zero area,
including empty input, raises. Simplicity is a precondition.
No input changes or references escape.

An owned `RationalPoint` represents (x/d, y/d) with the two
signed 128-bit numerators x, y and a shared positive 128-bit
`denominator` d. The constructor accepts a positive denominator
(default 1) and divides out the common GCD of all three integers.
Thus equality of stored triples is equality of coordinates. Each
coordinate in isolation may still have a common factor. Keep
the fields unmodified to preserve the canonical form.

## Argument and review

Sum the signed first moments of the D49 origin triangles. With
w the doubled signed triangle area, its centroid is (a+b)/3.
Thus the numerator pair is the sum of w(a+b) and the denominator
is three times the doubled signed polygon area. This argument
uses cancellation along shared sides and also works on concave
simple polygons. Reverse all three signs when area is negative.
Reversal of winding therefore leaves the result unchanged.

Each coordinate contribution has magnitude at most 4·10²⁷ and
fits signed 128 bits. The sum of magnitudes fits signed 256 bits
even with Int.max terms. The D49 bound keeps three times the sum
of weights inside 128 bits. For a simple polygon, doubled area
is at most 8·10¹⁸ and the centroid lies in its bounding box,
so the final numerators are at most 2.4·10²⁸. Check before
returning via an exact signed narrowing and widening round trip.
A nonsimple input with nonzero signed area may give a formal
moment ratio or raise on an unrepresentable result.

Compute the common factor by Euclid's algorithm (CLRS 4th ed.,
§31.2). Take each remainder with a positive divisor before its
magnitude, avoiding negation of the minimum signed integer.
The factor divides both numerators exactly. Normalization takes
O(log(d+1)) fixed-width steps for denominator d. At the specified
precision the two scans take O(n+1) time with constant storage.
All wide types are scalars. No floating conversion is used.

Test a signed triangle fan with a different anchor, grid triangles,
1,296 concave notches with rectangular cutouts, near cancellation
at determinant −1, a denominator beyond Int.max, a 32,772-vertex
path with a corrugated boundary and both winding directions.
Check 8,379 reductions against std.math.gcd on the overlap,
plus 128-bit extrema, invalid denominators and zero area. See the
[external replay](horizon.md#d50).
