# Decimal64 with special values

[Implementation](../src/datastructures/decimal_special.mojo) · [Examples](../examples/decimal_special.mojo) · [Boost.Decimal comparison](references.md#boostdecimal-special-values)

## E301 · Values, signs and diagnostics

Use [Decimal64](decimal64.md) for checked finite arithmetic.
Use `ExtendedDecimal64` to represent both zero signs, infinities
and NaNs as well. Finite values retain decimal64 precision and
the exponent of the least significant digit, called the quantum
exponent. For example, the sign and both places in `-0.00` survive
a text round trip.

```mojo
var x = ExtendedDecimal64.parse("-0.00")
var missing = ExtendedDecimal64.nan(404)
var limit = ExtendedDecimal64.infinity(negative=True)
```

All three are independent immutable values. They own their sign,
kind, magnitude and exponent. The representation is internal to
Kiln. There is no binary or decimal interchange encoding or global
floating-point environment.

| Operation | Contract |
|---|---|
| `ExtendedDecimal64(value, negative_zero=False)` | Copy a finite Decimal64. Only a zero input uses the optional sign. |
| `zero(exponent=0, negative=False)` | Clamp the exponent to [−398,369] and create a signed zero. |
| `infinity(negative=False)` | Return the selected signed infinity. |
| `nan(payload=0, negative=False, signaling=False)` | Require an integer diagnostic in [0,10¹⁵). Invalid values raise `DecimalSpecialError.invalid_payload`. |
| `kind()` | Return `DecimalKind.finite`, `infinity`, `quiet_nan` or `signaling_nan`. |
| `is_negative()` and unary minus | Read or invert the sign bit, also on zero and NaNs. Negation returns a copy. |
| `as_finite()` | Return an optional finite copy. Converting either zero loses its sign and preserves its scale. Nonfinite values return None. |
| `payload()` | Return an optional Int. Both NaN kinds include a payload, even when zero. All other kinds return None. |
| `same_representation(y)` | Test all fields, distinguishing signs, scales, NaN kinds and diagnostics. |

Finite magnitudes are below 10¹⁶ and the exponent lies in
[−398,369]. Infinity has zero magnitude. Both NaN kinds use the
magnitude field for their payload. Set the exponent to zero on all
nonfinite inputs. Negation only flips the sign. Observing a signaling
NaN preserves its kind. All operations in the table take constant
time and space.

### Text

`parse(text)` borrows a complete ASCII field. Accept an optional
sign followed by a [finite number](decimal64.md#text-and-cost),
`inf`, `infinity`, `nan` or `snan`. Special names ignore ASCII
case. Permit zero through 15 decimal digits immediately after
either NaN name. Check this length limit before validating the
payload characters. A longer suffix raises `invalid_payload`.
Malformed or empty input raises `invalid_syntax`. Whitespace,
parentheses and separators are invalid. Keep the sign through
finite rounding to zero. Overflow yields infinity of that sign.

Writing appends the finite spelling with any zero sign, or a
signed `Infinity`, `NaN` or `sNaN`. Omit a plus sign and a zero
payload. Other payloads use unpadded decimal digits. The text
recovers all stored fields. Parsing takes O(input bytes) worst
case and constant scratch, preserving no reference to the input.
Writing uses a bounded number of bytes and constant scratch,
plus the costs of the caller's writer.

The pinned standard library offers binary floating-point
classifiers and formatting. Kiln's finite decimal64 is the direct
overlap for the finite fields. Run `pixi run test-decimal-special`
and `pixi run example-decimal-special` for the
[checks](../tests/test_decimal_special.mojo).

## E302 · Classification

`is_finite()`, `is_infinite()` and `is_nan()` partition the
input domain. `classify()` returns a `DecimalClass` of `zero`,
`subnormal`, `normal`, `infinity`, `quiet_nan` or `signaling_nan`.
These observations have constant cost, ignore the sign and
preserve signaling NaNs. They do not perform binary conversion.

The smallest normal is 10⁻³⁸³. For a finite nonzero magnitude
m × 10ᑫ, compare m against 10^max(0,−383−q). With q ≥ −398 this
takes a single lookup among sixteen powers. The test respects
every representation of the same number. Zero is separate.

`decimal_class_counts[width](values)` borrows an immutable span,
returning six Int fields `zeros`, `subnormals`, `normals`,
`infinities`, `quiet_nans` and `signaling_nans` in a
`DecimalClassCounts`. Empty inputs give all zeros. The scalar
default uses `classify()`. Widths 2, 4, 8 and 16 gather fields
of full groups, evaluate five disjoint masks and subtract their
counts from the prefix length to obtain the signaling count.
Each partial sum is bounded by the span length. Process any
remaining elements individually. This takes O(n) worst-case
time and O(width) temporary space without heap allocation,
alignment assumptions or retained references.

The [tests](../tests/test_decimal_classify.mojo) compare shared
predicates with the pinned binary `std.math` classifiers on
common categories. Decimal subnormal limits use a separate
digit-count model. Run `pixi run test-decimal-classify` and
`pixi run example-decimal-classify`.

## E303 · Ordering values and representations

`a.numeric_compare(b)` returns an optional Int. Any NaN gives
None, including comparison with itself. For all other inputs
return −1 if a < b, 0 if equal, and 1 if a > b. Infinities
bound the finite numbers. Both zero signs compare equal.
Numerically equal finite values such as 1.20 and 1.2 form
a cohort, regardless of scale.

`a.total_compare(b)` always returns −1, 0 or 1. Zero means
`a.same_representation(b)`. Order the representations as follows.

1. Negative signs precede positive signs.
2. Within the positive half, take zero, positive finite values
   in numerical order, infinity, signaling NaNs and quiet NaNs.
3. Within a finite cohort, including zero, take increasing
   exponent. Within each NaN kind, take increasing payload.
4. Reverse this sequence for the negative half.

Thus `-0` precedes `-0.00`, which precedes `0.00`, then `0`.
Use a negative total comparison for a strict sorting predicate.
The [example](../examples/decimal_order.mojo) orders prices
that compare numerically equal.

Both functions observe without mutation or exceptions. Neither
quiets signaling NaNs. They use constant time and storage. The
finite comparison aligns exponents for gaps below 16 in Int128.
For larger gaps, a nonzero coefficient at the higher exponent
dominates any 16-digit coefficient at the lower exponent. A
zero coefficient only requires the sign of the other operand.
These disjoint categories and exact tie breaks give a total
order independent of any binary floating-point representation.

Run `pixi run test-decimal-order` and `pixi run example-decimal-order`.
The [tests](../tests/test_decimal_order.mojo) exercise a fixed
ordering table, all 12,288 power-of-ten representations for
each sign and small exact Int128 alignments.
