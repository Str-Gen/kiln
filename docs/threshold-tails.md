# Threshold tails

Use `ThresholdTail[True](u)` or simply `ThresholdTail(u)`
for observations strictly greater than u. Use
`ThresholdTail[False](u)` for the lower side. Ties at
the threshold count as observations without being peaks.
The cutoff is fixed and finite. For a fixed number of
extreme observations see [TailStats](streaming-tails.md).

## E325 · Selection and frequency

The state owns its data and stores no references to input
samples. Copies are independent. Mutations reject invalid
input atomically with `StatisticsError`. Scalar calls and
merges take O(1) time and space for binary64 with at most
`Int.max` observations. Batch operations use widths 1, 2,
4 (default), 8 or 16. The direction is a type parameter.

| Operation | Contract |
|---|---|
| Constructor | Start empty. Reject a nonfinite threshold with `nonfinite_input`. |
| `threshold()` | Return the original cutoff u. |
| `count()`, `len(tail)` | Number n of observations and k of strict peaks respectively, both initially zero. |
| `rate()` | Return k/n rounded once. Raise `insufficient_samples` if n = 0. |
| `update(x)` | Count a finite x and test strict membership. |
| `update_all[w](xs)` | Borrow m finite values. O(1+m) work and O(1) scratch. Empty has no effect. |
| `select[w](xs)` | Return a new list of all j selected values from these m inputs, without changing history. Empty returns empty. O(1+m) work and O(1+j) output. |
| `merge(other)` | Combine histories. Reject unequal thresholds with `invalid_rule`. A matching empty state is an identity. Both types must have the same direction. |
| `reset()` | Clear history and keep u and the direction. |

Reject `count_overflow` before checking new values and
`nonfinite_input` for any nonfinite sample, even outside
the tail. Selection and updates use the same predicate
and visit routine. Test complete blocks for finiteness
and emit the selected lanes from the least significant
set bit up. The last partial block uses the scalar rule.
This visits each selected value once, in arrival order.
Even when k and n exceed 2⁵³, a wide integer ratio gives
one rounding of the exact frequency.

Run `pixi run test-threshold-tail` for
[prefix comparisons](../tests/test_threshold_tail.mojo)
and `pixi run example-threshold-tail` for
[a temperature stream](../examples/threshold_tail.mojo).
