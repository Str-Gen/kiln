# D49 · Exact signed area

[Example](../../examples/signed_area.mojo) · [Native checks](../../tests/test_signed_area.mojo)

`doubled_signed_area(ring)` borrows a List of [IntPoint](convex_hull.md)
and returns twice the algebraic area as a signed 128-bit scalar.
Counterclockwise orientation is positive in Cartesian coordinates.
Close from last to first implicitly. An explicit closure, repeated
point or zero-length edge adds no term. Fewer than three points
give zero after validation. A self-crossing or multiply wound walk
adds lobes with their winding signs and multiplicities. This function
does not check simplicity. A coordinate outside [−10⁹,10⁹] or an
overflowing sum raises. No input is changed. No views are retained.

## Argument and review

Use the determinant sign convention of B25. Each cyclic edge
a→b contributes the oriented doubled area of triangle (0,a,b),
a.x·b.y−b.x·a.y. The edges to the origin cancel in pairs along
the closed chain. Translation adds one telescoping difference
per edge, reversing negates every contribution, and subdividing
a straight edge preserves its sum. These identities also cover
degenerate chains. No rounding is involved.

B25 validates before either multiplication. The determinant here
has magnitude at most 2·10¹⁸, within signed 64-bit Int. Even
Int.max such terms sum in magnitude to less than 2¹²⁴.
The scalar accumulator compares to the applicable signed 128-bit
boundary minus the term before adding. Subtract a positive change
only from the maximum and a negative one only from the minimum.
The bound makes these failures unreachable for valid rings. Direct
tests exercise the guards right at and past both extremes.

Time O(n+1), scratch O(1). The scan copies a fixed pair of Ints
and advances a single dependent wide accumulator per edge. No
vector implementation or allocation is required. The pinned
stdlib supplies the scalar widths and Lists. Compare a fan based
at the first vertex on all 66,430 walks through length five on
a 3×3 grid, with translations to the coordinate bounds, reversals
and explicit closure. Also check 32,769 windings around the full
bounding square and their cancellation, a crossing and failed
coordinate validation at different positions. See the [external
replay](horizon.md#d49).
