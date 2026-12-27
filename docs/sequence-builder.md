# Bounded sequence construction

`SequenceBuilder[T](limit, prefix)` takes an optional owned list.
The limit controls the number of elements, including the prefix.
Construction uses the existing allocation and leaves the remaining
capacity to grow on demand.

```mojo
from datastructures import SequenceBuilder

var data = iter(range(2, 13, 2))
var b = SequenceBuilder[Int](3)
print(b.extend(data))
print(b^.finish(), next(data))
```

The call transfers three elements. The resulting list contains 2,
4 and 6. The iterator still supplies 8 on the next pull.

| Operation | Behavior | Example | Checks |
|---|---|---|---|
| `repeat(n, value)` | Copy a value n times | [Initial prefix](../examples/repeat_values.mojo) | [Copy isolation](../tests/test_repeat_values.mojo) |
| `generate(n, make)` | Invoke a nonraising function n times in order | [Squares](../examples/generate_values.mojo) | [Calls and lifetime](../tests/test_generate_values.mojo) |
| `extend(source)` | Append the fitting prefix and return its length | [Resume iteration](../examples/extend_range.mojo) | [Spans and cursors](../tests/test_extend_range.mojo) |
| `finish_array[N]()` | Move exactly N elements into an array | [Fixed result](../examples/finish_array.mojo) | [Extents and cleanup](../tests/test_finish_array.mojo) |

## Limits and failure

Use `len(b)` and `b.remaining()` for constant-time sizing. A negative
limit or count raises `BuilderError.invalid_count`. A prefix longer
than the bound, an unrepresentable allocation size or a counted
append larger than the space left raises `capacity_exceeded`.
Counted appends check before invoking a generator or copying any
value. Allocation is subject to the normal `List` memory limits.

An iterator extension takes a mutable cursor and consumes owned
elements until exhaustion or the limit. Reaching the limit leaves
any following item available to the caller. A span extension copies
only the fitting prefix. Both return the number inserted. Repetition
and span extension require copyable elements. Generation and owned
iteration also accept move-only values.

`b^.finish()` transfers the list and allocation. `b^.finish_array[N]()`
consumes the builder on either outcome. A short or long sequence
raises `length_mismatch` after releasing its elements. Check the
length first to retain the option of adding more values.

Construction and list extraction are O(1). Append k values in
amortized O(k + 1) work, plus generator, copy and destruction costs.
A growth step can also move the previous prefix. A fixed-size finish
takes O(N) work and output space on success. A mismatch releases
the current prefix. The logical limit is independent of the list's
allocated capacity.

[Boost.Assign comparison and timings](f-series/review-wave46.md)
