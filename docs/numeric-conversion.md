# Checked conversions and inclusive bounds

Use [checked integer conversion](../examples/numeric_cast.mojo) when
an out-of-range value should reject a result. Use [range clipping](../examples/clamp_range.mojo)
to replace values at a specified limit. [Rounding](../examples/integer_rounding.mojo)
is an explicit policy on a conversion from a floating-point source.

## Convert to an integer

Import the functions, policies and errors from `datastructures`. Sources
are signed or unsigned 8-, 16-, 32- and 64-bit integers, Float32 and
Float64. Destinations are the same eight integer types. Pass a destination
dtype such as `.uint16`. The compiler checks the type pair and widths.

| Operation | Return or failure | Work and additional storage |
|---|---|---|
| `checked_cast[target, P](x)` | One independent scalar or an error at index zero | O(1) |
| `cast_lanes[target, P](v, active)` | `CastLanes` with owned values and three disjoint masks. Omit the mask for all lanes active. | O(w) |
| `checked_cast_many[target, w, P](span)` | An owned list in input order or an error at the first failing index | O(n+1) worst-case work and output, O(w) scratch |

Choose w in 1, 2, 4, 8 or 16. The batch default is 1. The lane
operation infers w. Inputs are borrowed for the call, never modified or
retained. A zero-length span yields an empty list. A failing conversion
does not publish a prefix. `NumericConversionError.size_overflow()`
precedes any scan if the result byte count would exceed `Int.max`.

| Active input after rounding | Lane mask | Scalar and batch error |
|---|---|---|
| Finite and below the target interval | `below` | `negative_overflow(i)` |
| Finite and above the target interval | `above` | `positive_overflow(i)` |
| Infinity or NaN | `nonfinite` | `nonfinite(i)` |
| Representable | None | None |

Inactive positions and invalid inputs have zero in `values`. An
inactive position sets no flags. Numeric comparisons on an integer
source are exact. A policy has no effect on such a source.

### Rounding before range checks

The optional `P: IntegerRounding` defaults to `Truncate` toward zero.
Use `RoundDown` for floor, `RoundUp` for ceiling and `RoundEven` for
nearest with ties to even. For example, −0.5 maps to zero with
`RoundEven` and fails for an unsigned destination with `RoundDown`.
A custom policy supplies a static `apply[d: DType, w: Int]` taking
and returning `SIMD[d, w]`. It must map each finite source to a
finite integral value in the source precision, independent of lane
and group width. It must be pure and use O(w) work and space.
The kernel substitutes zero for invalid and inactive inputs before
calling a custom rule. See the [away-from-zero test](../tests/test_integer_rounding.mojo).

For a target with p magnitude bits the rounded value must lie in
[−2ᵖ, 2ᵖ) if signed, [0, 2ᵖ) otherwise. Both endpoints are exactly
representable even when p = 64. Using a floating approximation of the
largest integer as an inclusive endpoint would accept some invalid
inputs. The four built-in operations preserve nonfinite values, so
the vector batch can combine both ordered comparisons and convert
only a wholly valid group. On failure it unpacks the first false
lane and checks its class. The mask-returning API substitutes zero
before any invalid floating conversion.

### Why the first error is correct

Intersect the target and source integer intervals using their sign
and bit counts. A bound that constrains the source fits in the source
type. Therefore no comparison needs a lossy cast. A full-range
intersection needs no scan. For narrowing batches wider than one,
use the same first-violation scan as clipping. Check before allocating,
then convert complete groups and finish the tail at width one. The
scalar path and floating batches validate as they copy. In both paths
a completed prefix contains exactly the representable conversions
of the corresponding inputs. This is the prefix invariant method of
CLRS, fourth edition section 2.1.

## Clip to an interval

Use `is_clamped(value, low, high)` to ask whether clipping keeps one
value. For spans use the following operations. All three borrow the
bounds and the span only for the call. A generic operation accepts a
final strict weak order `less(a,b)`. Omit it for natural order.
The in-place and copying operations require copyable elements.
Queries also work on borrowed noncopyable values.

| Operation | Effect | Cost for n values |
|---|---|---|
| `is_clamped` | Check bounds and membership without copying | At most three order comparisons and constant storage |
| `first_unclamped` | First index i that would change, or n. Empty returns 0. | O(i+1) generic comparisons, O(i+w) vector work |
| `clamp_range` | Replace outliers in place. Empty is unchanged. | O(n+1) comparisons, one copy per replacement for generic values |
| `clamped_range` | Return a new list, including for empty input | O(n+1) comparisons and output, one copy per generic value |

Generic operations use O(1) additional elements. Count copies,
comparisons and destructions at the cost of the element type.
In-place replacement destroys the old element and keeps storage and
indices fixed. An object tied to the replaced value can cease to exist.
Ties keep the original element even when it differs from the bound
in fields ignored by the comparator.

Reject `less(high, low)` with `ClampError.invalid_bounds` before
modification, including on empty input. Natural order also rejects a
NaN bound. A NaN element compares neither below nor above and is
preserved, as are signed zeros equal to either bound. Membership uses
the same two strict comparisons. A custom ordering must define the
desired treatment of any unordered values it accepts.

Supply an explicit power-of-two width 1 through 64 for numeric span
operations with natural order, e.g. `clamp_range[8](data, lo, hi)`.
The supported element types are exactly the conversion source types.
SIMD uses O(w) temporary values, loads only complete groups and
handles the suffix at width one. For group sizes from two through the
target's native width, the search checks the first group on its own,
then tests the union of four groups' outside masks. A zero union proves
the entire block satisfies the bounds. Revisit the first nonzero
block in input order. The trailing-zero count of the first nonempty
mask gives the earliest lane. This preserves prefix semantics across
group boundaries. The remaining search and wider configurations test
one group at a time.

## Validation

The native tests use the pinned `SIMD.try_cast` on matching integer
semantics, `std.math` rounding on exact dyadic inputs and `clamp` on
ordered values. They check all integer pairs against Int128 bounds,
active masks, threshold neighbors, first errors, custom policies,
reversed orders, record identity and floating-point bit patterns.
The [reference protocol](references.md#conversion-and-wire-panels)
and [wave review](f-series/review-wave11.md) give the Boost comparisons,
including the integer endpoints on which the range verdicts differ.
