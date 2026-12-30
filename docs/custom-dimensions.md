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
