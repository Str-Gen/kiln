# Iterative segment tree experiment

Branch: `experiment/iterative-segment-tree`. Native scalar Mojo **1.1.0
(8189361e)** experiment, with a compile-time monoid policy. Implementation,
example, and tests live in ignored `experiments/iterative-segment-tree/`.
This document is tracked; those local artifacts do not travel with the branch.
The experiment is not exported by the library or included in `pixi run test`.
The compiler pin and Pixi lockfile are unchanged.

## Contract

`SegmentTree[M]` owns a fixed-length snapshot. `M` conforms to `Monoid`:

- `comptime Value: Copyable & Deinitable` selects the stored aggregate type.
- `identity() -> Value` returns a two-sided identity.
- `combine(left: Value, right: Value) -> Value` preserves left-to-right order.

Both functions must be pure, deterministic, and non-raising. Combine must be
associative; identity must satisfy `combine(e,x) == combine(x,e) == x`.
Commutativity and inverses are unnecessary. The trait checks signatures, not
these algebraic laws. Value copies must provide independent value semantics.
Policy behavior must remain stable for the entire tree lifetime.

| Operation | Contract | Worst-case time |
|---|---|---|
| `SegmentTree[M]()` | Empty tree with identity aggregate | O(1) |
| `SegmentTree[M](values)` | Borrow a `List[M.Value]`, copy values, build bottom-up | O(n) |
| `len(tree)` | Logical value count, excluding padding | O(1) |
| `set(index,value)` | Copy value; require `0 <= index < n`; rebuild ancestors | O(log n) |
| `get(index)` | Return leaf copy; require `0 <= index < n` | O(1) |
| `query(start,end)` | Ordered aggregate of `[start,end)`; require `0 <= start <= end <= n` | O(log n) |
| `aggregate_all()` | Return root copy | O(1) |
| `copy()` | Independent snapshot, including all cached aggregates | O(n) |
| `reset(value)` | Fill all logical leaves with copies and rebuild; preserve length | O(n) |
| `reset()` | Reset all logical values to identity; preserve length | O(n) |
| Move `tree^` | Transfer ownership and consume source | O(1) |
| Destruction | Destroy owning storage and its values | O(n) |
| Storage | Contiguous owning `List`, plus size and leaf-base integers | O(n) |

Empty operations cost O(1); formally use O(n+1) and O(log(n+1)) for bounds that
include n=0 and n=1. These are operation-count bounds assuming constant-time
identity, combination, copy, move, and destruction, with constant-size values.
There are no runtime timing or speedup claims.

Empty ranges return identity, including `[0,0)` on an empty tree and `[n,n)`.
Empty trees reject every `get` and `set`. Invalid indices/ranges raise `Error`
before mutation, including in optimized builds. Oversized padded counts or
allocation byte sizes raise before allocation; allocation failure otherwise
follows stdlib List behavior. No operation resizes a tree.

Construction, set, and reset borrow their inputs without consuming them.
Queries/get/all return copies, never references to internal storage. Copies
remain valid after later updates, resets, moves, and destruction of the tree;
there are no public iterators or reference-invalidation rules. Synthesized
Mojo copy/move constructors delegate ownership to the stdlib List.

The included `IntSum`, `IntMin`, and `IntMax` policies select sum/zero,
minimum/largest Int, and maximum/smallest Int respectively. Sum requires all
intermediate sums to be representable; it does not detect overflow. Floating
point addition is not mathematically associative and is not included as an
exact sum policy. A custom approximate policy would need its own numerical
contract; tree grouping is not a promise of a left-fold floating-point result.

## Invariant, algorithm, and bounds

Let `b` be the least power of two at least `max(1,n)`. Allocate `2*b` slots,
with slot zero unused. Leaves `[b,b+n)` hold input copies; `[b+n,2*b)` hold
identities. Node `i` stores `combine(nodes[2*i],nodes[2*i+1])`.

For n>0, `n <= b < 2*n`: at most `4*n` aggregate slots suffice. Filling slots,
copying n leaves, and combining nodes from `b-1` down to 1 is O(n). Induction
on subtree height proves every node represents its contiguous interval in
input order. Identity padding therefore makes node 1 the exact whole-range
aggregate, even at non-power-of-two lengths. A compact unpadded `2*n` layout
would need extra care to preserve that root-order property.

A point set repairs exactly one ancestor per level, at most `log2(b)` combines.
Get copies one leaf; aggregate_all copies the root. Copy visits O(b) values.
Reset writes n logical leaves and rebuilds `b-1` nodes; identity padding is
retained. It does not perform n logarithmic point updates.

Query maintains a prefix accumulator, unresolved node interval, and suffix
accumulator whose ordered concatenation equals the requested range. An odd
left boundary is appended to the prefix. An odd right boundary is decremented
and prepended to the suffix. The remaining boundaries ascend one level.
Each iteration removes at most two boundary nodes and halves the unresolved
interval. Finally combine prefix then suffix. This preserves noncommutative
order in O(log(n+1)) combines with O(1) auxiliary aggregate slots and no recursion.

For variable-sized values, the table describes aggregate slots and operations,
not total payload bytes or copy work. For example, concatenated strings can
occupy O(L log(n+1)) payload bytes across levels, where L is total input text
length. Returning the whole string costs O(L), and repeated concatenation costs
must be accounted for separately. Strings are an ownership/order correctness
test, not a constant-cost performance example. Fixed-size affine transforms
provide an order-sensitive example satisfying the table's cost assumptions.

Foundation: CLRS, *Introduction to Algorithms*, **fourth edition**, Section 2.1
(loop invariants), Section 2.3.1 (divide and conquer), and Chapter 3 (asymptotic
analysis). This is an original iterative range-aggregation implementation, not
a claim that CLRS supplies this segment-tree listing.

## Stdlib and references

The installed 1.1.0 distribution supplies `lib/mojo/std.mojoc`, not source.
Inspected matching tag `mojo/v1.1.0` from https://github.com/modular/modular,
revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`:

- [`Mojo/stdlib/std/collections/__init__.mojo`](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/__init__.mojo): collection exports have no segment-tree range-aggregation API.
- [`Mojo/stdlib/std/collections/list.mojo`](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/list.mojo): owning length/fill initialization, indexed access, and copy behavior.
- `Mojo/stdlib/std/builtin/int.mojo`: machine-sized integer API.

Inspection copies reside in ignored `sources/mojo-stdlib/` in the original
checkout, retaining Apache 2.0 with LLVM Exceptions notices. No upstream source
was copied into the implementation. Compile/run validation exercises the
installed stdlib API. The roadmap's interval tree concerns intervals, not this
monoid range-fold contract; the inventory is not a proof about every module.

The [current metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
and [conceptual article](https://www.modular.com/blog/metaprogramming) informed
the policy interface. The pinned compiler is authoritative for syntax.

As already recorded in the [roadmap](roadmap.md), no suitable Boost segment-tree
counterpart has been identified. External comparison is deferred; no alternative
foreign library is introduced. There is no Boost comparison revision or result
for this experiment. Native array/function models provide correctness evidence.
See the project's [reference policy](references.md).

## Local validation and reproduction

All experiment code and tests are native Mojo. From a worktree containing the
ignored experiment directory:

```sh
pixi run mojo format \
  experiments/iterative-segment-tree/segment_tree.mojo \
  experiments/iterative-segment-tree/tests/test_segment_tree.mojo \
  experiments/iterative-segment-tree/examples/range_aggregates.mojo
pixi run mojo run -I experiments/iterative-segment-tree \
  experiments/iterative-segment-tree/tests/test_segment_tree.mojo
pixi run mojo run -O0 -I experiments/iterative-segment-tree \
  experiments/iterative-segment-tree/tests/test_segment_tree.mojo
pixi run mojo run -I experiments/iterative-segment-tree \
  experiments/iterative-segment-tree/examples/range_aggregates.mojo
pixi run fmt
pixi run test
pixi run build
```

The local runner contains seven test groups:

- Sum, min, and max: sizes `0,1,2,3,4,5,7,8,9,15,16,17,31,32,33,63,64,65`.
  Check every valid range against independent linear scans after construction,
  each of 32 updates, and both reset forms. Check every leaf and whole aggregate.
  Seed `20260930`; unsigned 64-bit recurrence `s = s*1664525+1013904223`.
  Updates mix generated indices with forced first/last indices; values are
  `(s >> 32) % 81 - 40`. Verify copies across mutation/reset.
- Empty/default construction, invalid indices/ranges, rejection before mutation,
  and independence from subsequent input-list mutation.
- Owned string concatenation at lengths 0 through 17: every range before and
  after each point update, both resets, copy independence, and returned values.
- Custom `Copyable, Movable` affine records modulo 97: every range checked by
  directly applying individual functions to inputs `0,1,13,96`, before/after
  every update and both resets. Covers noncommutative, non-implicitly-copyable
  user values and root order on a 19-leaf tree.
- Integer monoid associativity/identity examples and min/max at signed limits.

Generic numeric test helpers constrain `M.Value == Int` and explicitly `rebind`
at the test boundary because Mojo 1.1.0 does not refine the associated type
from that equality for overload resolution. Production code needs no rebind.

Results: all seven experiment test groups passed with optimized and unoptimized
Mojo 1.1.0 on Linux x86-64. The experiment example, repository formatting, full
native test suite, and package build passed. Experiment tests remain outside the
global test task. A clean checkout can run the native library suite without
experiment sources; recreating this experiment requires restoring its local
implementation, test runner, and example described above.
