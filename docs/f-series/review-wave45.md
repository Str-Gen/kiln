# F177–F180 · Function composition

[API](../function-adapters.md) · [Reference cases](../references.md#boosthof-function-adapters) · [Driver](../../benchmarks/function_adapters.mojo)

## Contract and checks

The two unary adapters share a representation in execution order.
That preserves the sequence of effects in either spelling and makes
nested calls pass owned intermediates directly. Exchanging a binary
signature twice restores its original argument order. The first
argument in a partial application lives inside the adapter. Lending
that field permits repeated use of a move-only context.

The tests cover destruction counts, different argument types,
captured state, early termination, nested calls and widths 1, 2, 4
and 8. Standard `map` and Kiln's `transformed` both accept the
resulting functions. The compiler rejected mismatched intermediate
types, a raising callback and an attempt to consume the stored
context on each call.

All 654,900 results from 130,980 pairs matched Boost.HOF exactly.
An independent check evaluated 5x + 5b, 5x + b, 7x − y,
7c − y and 7c − 25x − 26b. Boost supports further arities and
application patterns outside this scope.

## Measurement

Median nanoseconds to process 4,096 prebuilt integers on CPU 3,
AMD Threadripper PRO 9955WX. Three runs with two warmups and seven
timed batches each, identical arithmetic and consumed sums. The
direct Mojo column uses an ordinary callback with the same computation.
The driver also covers 1, 17, 257 and 65,539 elements. All 2,100
timed checksums agreed across the reference and both builds.

| Operation | Boost.HOF | Direct Mojo | Kiln |
|---|---:|---:|---:|
| Multiply after addition | 1,042 | 1,074 | 1,077 |
| Add after multiplication | 1,062 | 1,522 | 1,517 |
| Reverse arguments | 906 | 904 | 904 |
| Bind one argument | 899 | 904 | 899 |

The largest difference from the direct Mojo loop in this table
was five nanoseconds. The slower multiply-then-add case relative
to C++ also appears in the direct loop. These results concern
small arithmetic callbacks with statically known types.
