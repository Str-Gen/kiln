# Conditioning and convergence

Use binary64 with gradual underflow, round-to-nearest-even and
`--fp-mode contract=off`. Bounds here count arithmetic on fixed-size
machine values. Care is required when the result is poorly conditioned.
A large condition number describes sensitivity to input perturbations.
It does not measure the rounding error in a particular computation.

## E241 · Relative conditioning of a sum

[Source](../src/datastructures/summation_condition.mojo) · [Example](../examples/summation_condition.mojo) · [Tests](../tests/test_summation_condition.mojo)

`SummationCondition()` owns a count, the exact sum S and the exact sum A
of absolute values. All start at zero. `len(state)` includes zero terms.
Copies are independent. `push(x)` accepts one finite value.
`extend[width](xs)` borrows a possibly empty span and retains nothing.
Widths 1 (default), 2, 4 and 8 control finite checks and loads. Digits
accumulate lane by lane. No extra alignment is required. `merge(other)`
combines states without consuming the other. To double a state pass a
copy. Empty states are identities. There are no borrowed results.

Mutations are atomic. Raise `SpecialFunctionError.overflow(i)` if
the combined count would exceed Int.max, where i is the number of
additional terms that would fit. This check precedes element validation.
Reject infinities and NaNs with `nonfinite_argument(i)` at the first
zero-based input index (zero for a scalar). Bulk updates work on a
private copy until every input has passed.

Queries leave the state intact. `sum()` and `l1_norm()` round S and A
once, with positive zero for an exact zero and signed infinity on
overflow. `condition_number()` rounds A / |S| once, directly from the
exact integers. An empty or all-zero state gives NaN, nonzero terms
cancelling exactly give positive infinity, and a ratio too large to
round to a finite value gives positive infinity. For example, two
copies of the greatest finite value have condition one even though
both rounded totals overflow. For relative input errors bounded by
δ the absolute sum error is at most δA by the triangle inequality.
Choosing the perturbation signs to agree attains this bound.

### Invariants and cost

Each finite value is a signed multiple of 2⁻¹⁰⁷⁴. Its integer has at
most 2,098 bits and at most 53 consecutive significant bit positions.
Split it into at most two base-2⁶⁰ digits. Add them to corresponding
signed and unsigned totals held as uncarried signed Int128 digits.
Every digit stays below 2¹²³ in magnitude for up to Int.max terms,
with room for final carries. The total needs at most 2,161 bits.
Each array holds 37 digits. Exact digit addition proves that all
partitions and merge orders yield identical answers.

Normalize copies for reads. The shared product rounding code uses
guard and sticky bits, including the case of no discarded bits.
For a nontrivial ratio remove the common low zero digits, repack the
magnitudes into 32-bit words and use the exact quotient and residual
from [rational conversion](big-rational.md). No reduction by GCD
is necessary. The accumulator occupies two fixed arrays and one Int.
Construction, scalar updates, merging and queries have bounded O(1)
time and space for binary64 with 64-bit counts. Extending by n values
takes O(1+n) time and O(1) scratch. Only a ratio query may need
bounded dynamic integer storage.

The tests compare representable short totals with pinned
`SIMD.reduce_add`. It performs rounded arithmetic. Independent
integer and rational models check accumulation, and explicit midpoint
fixtures check the final rounding shared by rational conversion.
