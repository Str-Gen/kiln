# Function composition and binding

For heterogeneous arguments, see [tuple calls](tuple-calls.md).

These four adapters own their callbacks. Each result is itself a
callable, with input and result types inferred from the stages.
The number of calls follows demand. Creating an adapter runs no
callback.

```mojo
from datastructures import flow, transformed

var x: List[Int] = [-3, 1, 7]
var f = flow(lambda (v: Int) -> Int: v * v, lambda (v: Int) -> Int: v + 2)
for result in transformed(x, f^):
    print(result)
```

This prints 11, 3 and 51. `transformed` takes ownership of `f`.
It runs both stages once for each value requested.

| Call | Applying the result | Example | Tests |
|---|---|---|---|
| `compose(g, f)` | `g(f(x))` | [Label a score](../examples/compose.mojo) | [Order and moves](../tests/test_compose.mojo) |
| `flow(f, g)` | `g(f(x))` | [Transform a list](../examples/flow.mojo) | [Lazy and packed inputs](../tests/test_flow.mojo) |
| `flip(f)` | Given `b, a`, call `f(a, b)` | [Reverse a subtraction](../examples/flip.mojo) | [Mixed types](../tests/test_flip.mojo) |
| `partial(f, a)` | Given `b`, call `f(a, b)` | [Fix a threshold](../examples/partial.mojo) | [Independent contexts](../tests/test_partial.mojo) |

## Types and lifetime

`compose` and `flow` connect `def(var A) -> B` with `def(var B) -> C`.
The intermediate B moves directly into the next stage. Nest either
operation for longer chains. `flip` takes `def(var A, var B) -> C`.
Each argument moves once into the wrapped call.

`partial` takes `def(A, var B) -> C` and owns one A. It lends that
value to every invocation. A move-only A works because the callback
can borrow it repeatedly. Pass a named move-only value with `^`.
The context dies with the adapter. References captured by a callback
retain their original lifetime constraints.

Callbacks must be nonraising. All signatures describe fixed arities.
The adapters store the callbacks and any bound value inline. They
add no heap allocation and constant work per stage. The callbacks
themselves may allocate. SIMD arguments pass through as ordinary
values. Lane behavior comes from the callback.

[Boost.HOF comparison and measurements](f-series/review-wave45.md)
