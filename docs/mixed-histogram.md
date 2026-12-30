# Mixed histograms

[Axes](../src/datastructures/mixed_axes.mojo) · [Boost.Histogram panels](references.md#boosthistogram-mixed-axes)

## E293 · Heterogeneous coordinates

For [regular floating axes](multidimensional-histograms.md), a
`Histogram[rank]` uses the same coordinate type in every dimension.
Use `MixedAxes` when coordinates or classifiers differ. For example,
the [service example](../examples/mixed_axes.mojo) classifies an
integer day, a floating latency and a string together.

```mojo
var axes = MixedAxes((
    IntegerAxis(1, 32),
    VariableAxis([0, 10, 50, 100, 500]),
    CategoryAxis[String](["api", "worker"]),
))
var bins = axes.indices((7, 50.0, String("worker")))
```

The result is [6, 2, 1]. Each coordinate goes directly to its
classifier. Integers retain their full precision. `MixedAxes` takes
ownership of a nonempty tuple in one move per axis. The type
parameter pack fixes the rank and maps the associated coordinate
types to a `Point` tuple at compile time. Repeated axis types are
independent. Use a one-element tuple for rank one.

- `bins()` returns an array of regular bin counts in axis order.
  `indices(point)` returns a new index array, including logical
  flow indices even if a flow is disabled. Neither retains its
  argument. For rank r allow O(r) work and output space plus
  the cost of the r length queries or classifications.
- `source_axis[d]()` copies the original axis at zero-based
  compile-time position d. The compiler checks the position.
  Copying a tuple copies each underlying axis independently.

For B regular bins, use indices 0 through B−1. Ordered axes
return −1 below the range. All axes return B for high or unknown
values. Floating axes put NaN there too. The upper endpoint
stays excluded even when overflow storage is disabled.

| Classifier | Coordinate and bins | Worst-case cost |
|---|---|---|
| [IntegerAxis](blue1/integer_histogram.md) | Int, one per integer in [low, high) | O(1) |
| [HistogramAxis](multidimensional-histograms.md) | Float64, regular half-open bins | O(1) |
| VariableAxis | Float64, consecutive half-open edge pairs | O(log B) lookup, O(B) construction and copy |
| CategoryAxis[K] | K, equality with labels in input order | At most B comparisons per lookup, O(B²) comparisons to validate and B copies to construct |

`VariableAxis(edges)` copies at least two finite strictly increasing
edges. Binary search finds the first edge greater than x. Its
predecessor is the desired bin. `edge(i)` reads a boundary for
0 ≤ i ≤ B in O(1). `CategoryAxis[K](labels)` copies distinct
labels. The first matching position is unique. An empty set
of labels classifies every value as overflow. `label(i)` copies
one label for 0 ≤ i < B. Require stable equivalence and account
for K's own equality, copy and storage costs. Both axes keep
O(B) elements independent of the source list's spare capacity.
Invalid definitions raise `HistogramError.invalid_axis` and invalid
accesses raise `invalid_index`.

A [BinningAxis](../src/datastructures/binning_axis.mojo) supplies
`Coordinate`, a compile-time `ordered` flag, a nonnegative length
and a pure `index(x)` following the same rules. Default flow
preferences store underflow for ordered axes and overflow for
all axes. Override `has_underflow()` or `has_overflow()` to
change a default. Operations must be stable under copying.

Run `pixi run test-mixed-axes` and `pixi run example-mixed-axes`.
The [tests](../tests/test_mixed_axes.mojo) include a custom parity
classifier, extreme integer positions, compact snapshots and
comparisons with the existing one-dimensional implementations.
The pinned standard library supplies heterogeneous tuples, arrays
and lists. It has no matching classifier family.
