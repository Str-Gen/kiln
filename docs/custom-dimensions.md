# Custom dimensions

[Dimension implementation](../src/datastructures/dimension_system.mojo) · [Examples](../examples/dimension_system.mojo) · [Boost.Units checks](references.md#boostunits-custom-dimensions)

## E305 · Choosing a basis

An application may use frames, channels or transactions as
independent dimensions. Define one `DimensionBase` type per
concept with a static display symbol, then list the types once
in the desired order.

```mojo
from datastructures import DimensionBase, DimensionSystem, Dimension


struct Frame(DimensionBase):
    comptime symbol: StaticString = "frame"


struct Second(DimensionBase):
    comptime symbol: StaticString = "s"


comptime Video = DimensionSystem[Frame, Second]
comptime Rate = Dimension[Video, 1, -1]
```

`Rate()` writes as `frame s^-1`. The two integers are the
exponents of the two bases in declaration order. A symbol is
a label. The base type and the order in its system determine
identity. Changing either changes the dimension type. Two
separately defined bases can have the same display symbol.
Use distinct labels for readable output.

| Operation | Contract |
|---|---|
| `DimensionSystem[*Bases]` | Nonempty ordered system of unique types with nonempty symbols. `validate()` and construction check the requirements at compile time. |
| `Video.rank`, `Video.index[Frame]()` | Number of bases and zero-based index of a named member. A missing type is a compile error. |
| `Video.symbol[i]()` | Static borrowed label at a compile-time position in [0,rank). |
| `Video.Base[Frame]`, `Video.Scalar` | Dimension types for a unit vector and the zero vector. |
| `Dimension[Video,*powers]` | Require one integer per base in [−1024,1024], including zeros. No mutable runtime data. |
| `Rate.exponent[Second]()`, `Rate.is_scalar()` | Get a member's exponent and test for the zero vector. |
| `Rate().powers()` | Return an independent array of Int in declaration order. |
| `write_to` | Append nonzero powers in declaration order. Omit an exponent of one. Write 1 for the zero vector. |

Every named base appears once, so the vector generated for it
has a single one. The pinned standard library's `TypeList`
supports membership and `ParameterList.Tabulate` generates
these components at compile time. The system checks O(r²)
type pairs for rank r. These checks do no runtime work.
A dimension stores no runtime fields. Lookup and scalar tests
return constants. Materializing all powers takes O(r) time
and output space. Writing takes O(r + output bytes) work and
O(1) scratch apart from the writer. No operation invalidates
other values.

Use [SIQuantity](si-units.md) for the existing seven fixed
SI dimensions, binary64 measurements and temperature API.
Run `pixi run test-dimension-system` and
`pixi run example-dimension-system` for the
[typed checks](../tests/test_dimension_system.mojo).

## E306 · Dimension algebra

Multiplication combines exponents by addition. Division
subtracts the right-hand exponents. Both operands must belong
to the same ordered system. Derived dimensions have exactly
the same type as an explicit vector of their exponents.

```mojo
var seconds = Video.Base[Second]()
var frames = Video.Base[Frame]()
var rate: Rate = frames / seconds
var back: Video.Base[Frame] = rate * seconds
var area = frames.power[2]()
var count: Video.Base[Frame] = area.root[2]()
```

`power[n]()` multiplies each component by the same integer in
[−1024,1024]. A zeroth power always gives the scalar dimension.
`root[n]()` divides each component by an integer in [1,1024].
Each division must be exact, even for negative powers. Every
result component must still be in [−1024,1024]. The compiler
checks the return type itself so a type alias formed with
`type_of` cannot hide an inexact root. Equivalent symbolic
expressions may initialize each other only after the compiler
establishes component equality.

The type of each base represents an independent generator.
The exponent of that generator in a product is the sum of its
two multiplicities, with division contributing the opposite
multiplicity. Thus corresponding exponents cancel exactly,
and the result is independent of grouping whenever all
intermediate dimensions are representable. Each transformation
computes r constant components in addition to validating the
system. A product of two exponent parameters has magnitude
at most 1024². These operations produce fresh fieldless values,
take O(1) runtime work and space and borrow no storage.

Run `pixi run test-dimension-algebra` and
`pixi run example-dimension-algebra` for the
[checks](../tests/test_dimension_algebra.mojo) and
[example](../examples/dimension_algebra.mojo).

## E307 · Exact scales

Use [`ExactUnit[Dim,n,d]`](../src/datastructures/exact_unit.mojo)
to specify a linear unit worth n/d coherent units of dimension
Dim. The default scale is one. The scale must be positive after
[static ratio](static-ratio.md) reduction. Its terms must fit
Int and the denominator must be nonzero. Equivalent fractions
give the same type. The associated `Dim` and `Scale` types expose
the dimension and reduced ratio. Units carry no runtime fields.
Writing a unit displays any nonunit scale before the dimension
in O(rank + output bytes) work.

```mojo
comptime Foot = ExactUnit[Length, 381, 1250]
comptime Inch = ExactUnit[Length, 127, 5000]
var inches = Foot().convert(Rational(7, 2), Inch())  # 42/1
```

Here `Length` denotes a dimension with metres as its coherent
unit. The [complete example](../examples/exact_unit.mojo) defines
the system. `source.convert(x, target)` takes an exact
[`Rational`](checked-values.md) reading in the source unit and returns
a new one in the target unit. The compiler requires identical
dimensions and systems. There are no offsets. Zero converts
to zero. A reduced result outside the signed 64-bit numerator
and positive signed 64-bit denominator bounds raises
`RationalError.overflow`.

For scales n/d and m/e reduce the ratio ne/(dm) to a/b at
compile time. Each product fits in 126 bits. If the reduced
terms fit, apply ordinary checked rational multiplication.
Otherwise, for a nonzero x = u/v, cancel gcd(u,b) and gcd(v,a)
before multiplying. Each input fraction was already reduced,
so the remaining factors cannot cancel. If the remaining a is
above 2⁶³ or b exceeds 2⁶³−1 the result cannot fit. Otherwise
each product has magnitude at most 2¹²⁶ and the final signed
bound check distinguishes −2⁶³ from +2⁶³. Thus intermediate
scale ratios can exceed 64 bits without losing a valid answer.

Allow O(log(1+M)) word operations for Euclid on maximum term
magnitude M and O(1) space. Conversion borrows without mutation
or allocation. See the [native checks](../tests/test_exact_unit.mojo).
Run `pixi run test-exact-unit` and `pixi run example-exact-unit`.

### Integral counts

`source.convert_counts[width](input, target, output)` converts
an `ImmSpan[Int64, _]` to a separate `MutSpan[Int64, _]` of the
same length. The units must have the same dimension. Accept
widths 1 (default), 2, 4, 8 and 16. The spans may start at any
element. The operation retains no borrows, allocates nothing
and accepts two empty spans.

Require equal lengths before scanning or raise
`UnitCountError.length_mismatch()`. Check all inputs before
writing. At the first invalid index i raise `inexact(i)` for a
fractional result, otherwise `overflow(i)` for an integer outside
Int64. Every error leaves the destination unchanged.

For reduced factor a/b, an admissible input is exactly bk
where both bk and ak fit Int64. Let M = max(a,b), L =
floor(2⁶³/M) and H = floor((2⁶³−1)/M). The admissible k
range is [−L,H]. If M exceeds 2⁶³ only zero fits.

Write b = 2ˢu with u odd. At compile time find the inverse
v of u modulo 2⁶⁴. From v = 1, each update v ← v(2−uv)
squares the error 1−uv, doubling the number of correct low
bits from at least one to 64 in six iterations. The check
multiplies the input by v, adds L shifted left s and rotates
right by s. Each operation is a permutation of words. For
an admissible input this yields exactly k+L because
L+H ≤ 2⁶⁴⁻ˢ−1. Every integer in [0,L+H] has one such input.
Hence one unsigned comparison with L+H suffices. For b
above 2⁶³ the same zero-only test can use the identity
permutation.

Report the first failing lane from the mask. Only that
element needs a scalar remainder to distinguish a fractional
result from overflow. For validated inputs, arithmetic shift
right by s divides bk exactly by 2ˢ. Multiplication by av
modulo 2⁶⁴ then gives the bit pattern of ak. An overwide
scale can only produce zero from zero. The identity
conversion skips validation. Each pass finishes any partial
group one element at a time. Worst-case work is O(n) and
scratch space O(width).

## E308 · Mixed quantities

Bind a reading to a unit with `Foot.Quantity(x)` or
`Foot().quantity(x)`. The type owns one rational. Its
`Unit`, `Dim` and `Scale` are compile-time constants.
`value()` copies the reading in its own unit. Use
`to(other_unit)` to return a quantity in another unit of
the same dimension. Assignment alone never changes scale.

```mojo
var a = Foot.Quantity(Rational(2))
var b = Inch.Quantity(Rational(3))
var distance: Inch.Quantity = a + b  # 27 inches
var in_feet = distance.to(Foot())   # 9/4 feet
```

All binary operations require one dimension system. Addition,
subtraction, conversion and comparison also require equal
dimension vectors. There are no offsets or implicit unit
changes. Each operation leaves its operands intact.

| Operation | Result |
|---|---|
| `-x` | Negate the reading and keep the unit. |
| `x + y`, `x - y` | Return the sum or difference expressed in the largest common tick. |
| `x * y`, `x / y` | Multiply or divide readings and scales, and add or subtract the exponent vectors. Reject division by zero with `RationalError.division_by_zero`. |
| `x.compare(y)`, six comparisons | Return −1, 0 or 1 for less, equal or greater, or the corresponding Boolean. Compare the physical amounts even when the common scale would be unrepresentable. |
| `write_to` | Append the reading followed by the unit in brackets. |

For positive reduced scales n/d and m/e the greatest common
tick is gcd(n,m)/lcm(d,e). Indeed, clearing denominators
with de gives integers ne and dm, whose greatest shared
integer divisor is g = gcd(ne,dm). By coprimality within
each scale this is gcd(n,m) gcd(d,e). Thus the readings
in ticks are the originals multiplied by a = ne/g and
b = dm/g respectively. Swapping the arguments yields the
same result unit.

For readings u/v and w/z, compare uaz with wbv directly.
Both magnitudes are below 2²⁵², so signed 256-bit products
suffice. For a sum or difference first try converting both
readings to ticks. If either conversion overflows, form
(uaz ± wbv)/(vz) in full. Its numerator magnitude is below
2²⁵³ and its denominator is less than 2¹²⁶. Find the gcd
from the remainder of the absolute numerator modulo the
denominator and divide before narrowing. Thus cancellation
between overwide readings still works. For example, with
M = 2⁶³−1, 2/M in scale M minus M in scale 1/M yields M
ticks of size 1/M, even though 2M does not fit.

The compiler rejects any resulting dimension or reduced
scale outside the static bounds. For representable units,
raise `RationalError.overflow` only if a final reduced reading
does not fit, including negation of the signed minimum.
Construction, reading, negation and comparison take O(1)
time. Conversion and binary arithmetic take O(log(1+M))
word operations for maximum input magnitude M, including
scale terms. All use O(1) runtime storage and allocate
nothing. Writing takes O(rank + output bytes) work plus
the writer's storage. See the [complete example](../examples/mixed_quantity.mojo)
and [tests](../tests/test_mixed_quantity.mojo). Run
`pixi run example-mixed-quantity` and `pixi run test-mixed-quantity`.
