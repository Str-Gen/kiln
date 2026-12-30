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

For the reduced factor a/b, divisibility by b is necessary
and sufficient for a whole result. Divide unsigned magnitudes,
including 2⁶³ for the signed minimum. A denominator above 2⁶³
admits only zero. Compare each exact quotient to the signed
limit's magnitude divided by a before multiplying. The second
pass can then write the validated magnitudes with the original
sign. The identity conversion needs no range scan. Full groups
use lane masks and the first set bit preserves input order.
Each pass finishes any partial group one element at a time.
Worst-case work is O(n) and scratch space O(width).
