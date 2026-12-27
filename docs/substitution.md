# Generating, replacing and gathering values

Use an iterator to request just a prefix or to build a single-pass
pipeline. Use an indexed view if the same source cell should appear in
several positions. The [implementation](../src/datastructures/substitution.mojo)
works with the existing [transforms and scans](lazy-ranges.md).

```mojo
from datastructures import filtered, replaced_if

var x: List[Int] = [-4, 0, 9, 0, 7, -2]
var nonzero = filtered(x, lambda v: v != 0)
var clipped = replaced_if(nonzero^, lambda v: v < 0, 0)
print(clipped.collect())
```

The result is `[0, 9, 7, 0]`. Replacement happens after selection, so
the new zeros stay. The input list remains intact.

| Operation | Task | Runnable client | Native checks |
|---|---|---|---|
| Bounded generation | `pixi run test-generated` | [Odd numbers](../examples/generated.mojo) | [Pulls and lifetimes](../tests/test_generated.mojo) |
| Replace one value | `pixi run test-replaced` | [Missing readings](../examples/replaced.mojo) | [Standard map and floats](../tests/test_replaced.mojo) |
| Replace on a predicate | `pixi run test-replaced-if` | [Clipping](../examples/replaced_if.mojo) | [Call order and SIMD](../tests/test_replaced_if.mojo) |
| Read or write by index | `pixi run test-permutation-view` | [Aliased positions](../examples/permutation_view.mojo) | [Order and writes](../tests/test_permutation_view.mojo) |

## Single-pass callbacks

`generated(n, make)` invokes a non-raising zero-argument function once
per successful pull. A negative n raises `ViewError.invalid_start`.
For n = 0 the function never runs. The iterator reports its exact
remaining length in both bounds. Results can be move-only.

`replaced(source, old, new)` tests `x == old`. `replaced_if(source,
test, new)` runs a non-raising predicate on x. Both borrow a list or
consume an owned iterable, including a span or a transferred pipeline.
Pass `^` to transfer a named owned source. A match yields a fresh copy
of new. Otherwise the value pulled from the source passes through.
The source can supply a copy, as when borrowing a list.

Both adapters retain the source bounds and stop permanently at the
first exhaustion. `collect()` consumes only what remains into a new list.
Breaking early runs no further callbacks. Keep captured references and
borrowed storage valid until the iterator dies. Construction and each
pull use O(1) adapter work and space excluding element and callback
operations. Collecting n values needs O(n) output and amortized O(n)
work. The initial reservation uses the lower bound up to 1 MiB.

For a pure numeric test, supply `ReplaceValue(old, new)` or
`ReplaceIf(predicate, new)` to [transform_lanes](lazy-ranges.md#independent-simd-lanes).
One group can be evaluated ahead. A lane predicate must agree with
its scalar operation. Supported widths are 1, 2, 4, 8, 16, 32 and 64.
Numeric equality matches either signed zero, while a NaN target matches
nothing. Partial drains retain pending results in order.

## An indexed view

`PermutationView(span, indices^)` takes a list of zero-based offsets.
Use `indices.copy()` to keep a separate list. Omissions, repetitions
and empty orders are valid. All offsets are checked at construction.
`v.offset(i)` gives an original position, and `v[i]` borrows its
cell with the mutability of the source. Invalid source or logical
positions raise `ViewError.index_out_of_bounds`. Unlike an
[in-place permutation](sequence-rearrangement.md), the view leaves
the source order alone.

A copy owns its own index list and aliases the same data. Repeated
indices see all writes to that cell. Use `for ref item in view` to
update even move-only records. For copyable records the standard
iterator interface can also return owned elements. Keep source storage
stable for all views and borrowed cells, and retain the view for its
iterator. Construction and copying cost O(m) time for m offsets. The
plan occupies O(m) entries. Indexing and iterator steps cost O(1)
excluding copies. See [measurements and comparison](f-series/review-wave43.md).
