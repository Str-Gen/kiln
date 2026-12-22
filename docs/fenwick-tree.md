# Fenwick tree

`FenwickTree` implements CPU scalar prefix sums and dense frequency tables in
pure Mojo **1.3.0 (421b1046)**.
Import it with `from datastructures import FenwickTree`.
Its native tests are included in `pixi run test`; the frequency example runs with `pixi run example-fenwick-tree`. The compiler pin and lockfile
are unchanged. There is no SIMD optimization or measured speedup claim.

## API and bounds

`FenwickTree[dtype = DType.int64]` accepts `.int8`, `.int16`, `.int32`, and `.int64`.
Its scalar value type is `SIMD[dtype, 1]`; width one is not a vectorized algorithm.
The size is fixed at construction. Indices are zero-based, ranges half-open.

| Operation | Contract | Worst-case time |
|---|---|---|
| `FenwickTree(count=0)` | Own count zeros; negative count raises Error | O(n) |
| `FenwickTree(values)` | Copy a typed List or immutable span, without inheriting excess capacity | O(n) |
| `len(tree)` | Fixed size, including zero | O(1) |
| `add(index, delta)` | Mutate a point by signed delta; require 0 <= index < n | O(log(n+1)) |
| `prefix_sum(end)` | Sum [0,end); require 0 <= end <= n; end=0 returns zero | O(log(n+1)) |
| `range_sum(start,end)` | Sum [start,end); require 0 <= start <= end <= n; empty range returns zero | O(log(n+1)) |
| `get(index)` | Return point value; require 0 <= index < n | O(log(n+1)) |
| `set(index,value)` | Replace point using an additive difference; same bounds as get | O(log(n+1)) |
| `copy()` | Independent owning copy of all aggregate cells, including empty trees | O(n) |
| `reset(value=0)` | Fill every logical value; preserve size and allocation; empty is a no-op | O(n) |
| `to_list()` | Independent snapshot of logical values in input order | O(n) |
| Move `tree^` | Transfer ownership; consume source | O(1) |

Empty operations cost O(1); the conventional O(n) and O(log n) bounds are stated
with that convention. Invalid bounds raise before mutation, including in optimized
builds. Point operations always reject empty trees. No references or iterators
escape; returned scalars, lists and copied trees survive reset or destruction.
The container is not internally synchronized. Allocation failure follows stdlib
List behavior. Assignment also incurs destruction of the old destination.

Storage is one owning List containing n scalar aggregate cells, O(n), with no
separate copy of the logical values. Queries and updates allocate no auxiliary
containers. Build/reset use O(1) auxiliary storage beyond the owned buffer;
copy and snapshot require O(n) output storage. Bounds assume constant-time scalar
arithmetic and memory access; they do not bound allocator wall-clock latency.

Arithmetic is modulo 2**b, interpreted as a signed b-bit value, as validated for
Mojo's scalar SIMD integer arithmetic. This gives an abelian group with zero and
subtraction, including at overflow. Exact mathematical answers require results
to fit the selected signed type. Intermediate wrapping is permitted and cancels
correctly; `set` also works when its difference wraps. No checked-overflow errors
or floating-point semantics are promised. Frequency users maintain nonnegative,
representable counts themselves; negative values/deltas are allowed. Rank/select
by cumulative frequency and range updates are outside this API.

## Invariant and correctness

CLRS, *Introduction to Algorithms*, **fourth edition**, Section 2.1 provides the
loop-invariant proof method and Chapter 3 the asymptotic-analysis foundation.
This is not a claimed CLRS Fenwick-tree implementation or section citation.

For zero-based cell i, let `start = i & (i+1)`. The cell stores the sum of logical
values in `[start,i+1)`. All equalities below hold in the integer group above.

- Build starts with raw values. In increasing i order it adds each completed
  block once to `parent = i | (i+1)`, if parent < n. Earlier child blocks are
  complete and disjoint from the parent's own value. Each cell has at most one
  propagation: O(n), rather than n logarithmic point updates.
- Prefix queries read cell `end-1` then clear the lowest set bit of end. Each
  step consumes a disjoint suffix block; the remaining prefix ends at its start.
  The sum of consumed blocks plus the remaining prefix is invariant. At most
  one step per set bit gives O(log(n+1)).
- Adding a point delta follows `i | (i+1)`, visiting precisely the containing
  aggregate blocks. Each step sets another low bit, so there are O(log(n+1))
  steps. Other blocks do not contain the point and remain unchanged.
- Range sums subtract two prefixes. Get is a one-element range. Set computes
  the difference from get and adds it, preserving the same bounds.
- Reset fills raw values and applies the linear build again. Snapshot copies
  aggregates and undoes each build propagation in decreasing i order; each
  child is still a completed block when subtracted. This inversion is O(n).

Index arithmetic never negates a potentially minimal signed Int or allocates
n+1 cells. For i<n, i+1<=n is representable. A parent may equal or exceed n,
which terminates propagation before access.

## Stdlib and external references

The installed 1.1.0 distribution supplies `lib/mojo/std.mojoc`, not source files.
Source inspection used the matching `mojo/v1.1.0` revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce` of https://github.com/modular/modular:

- [`Mojo/stdlib/std/collections/__init__.mojo`](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/__init__.mojo):
  exports List, Counter, Dict, and other collections, with no Fenwick export.
  Counter addresses keyed counts; FenwickTree adds dense cumulative sums.
- [`Mojo/stdlib/std/collections/list.mojo`](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/list.mojo):
  inspected capacity construction, copy, reserve, and indexing. List provides
  owning storage. Its copy preserves spare capacity, so the input constructor
  explicitly allocates by live length to preserve O(n) tree storage.
- License: Apache 2.0 with LLVM Exceptions; retain source notices and upstream
  license. Inspection copies are ignored under `sources/mojo-stdlib/` and the
  existing `profiling/order-statistic-tree/stdlib/`.

The [current metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
and [conceptual article](https://www.modular.com/blog/metaprogramming) informed
compile-time dtype selection; syntax and all four specializations were checked
with the installed compiler.

As already recorded in the [roadmap](roadmap.md) and [reference policy](references.md),
no suitable Boost Fenwick counterpart has been identified. The external comparison
is deferred, with no new upstream implementation dependency, revision, or benchmark.
Native correctness uses an independent plain-list model, not a foreign runtime.

## Reproduction and validation

From the repository root:

```sh
pixi run fmt
pixi run test
pixi run build
pixi run example-fenwick-tree
mkdir -p profiling/fenwick-tree
pixi run mojo build -O3 --sanitize address -I src tests/test_fenwick_tree.mojo \
  -o profiling/fenwick-tree/tests-asan
profiling/fenwick-tree/tests-asan
```

Implementation: `src/datastructures/fenwick_tree.mojo`; durable tests:
`tests/test_fenwick_tree.mojo`; example: `examples/frequencies.mojo`. These use
only the public package and installed stdlib. Tests additionally inspect the
private block invariant. Ignored experiments, profiles and upstream sources are
not required by the default tests, examples or package build. Generated binaries
and local validation logs belong under `profiling/fenwick-tree/`.

The four native test groups cover:

- All 1,093 sequences of lengths 0..6 over {-1,0,1}, with every range and
  aggregate-block invariant checked against a direct sum.
- 9,600 deterministic mixed add/set operations: 240 for each of 10 sizes
  (1,2,3,7,8,9,31,32,33,65) and four signed widths. LCG seed 20260930,
  multiplier 6364136223846793005, increment 1442695040888963407, UInt64 wrapping.
  Periodic full checks include every prefix, point, range, block, and snapshot.
- Empty/singleton boundaries, negative/reversed/out-of-range indices, and
  rejection without mutation; zero and nonzero resets, independent copies and
  snapshots, ownership transfer, and construction from excess-capacity input.
- Signed 64-bit extrema, overflowing sums/differences, and reset at the maximum.

No elapsed-time benchmark or external performance comparison is reported.

Promotion validation passed on 2026-09-30 with Mojo 1.1.0 (8189361e):
`pixi run fmt`, `pixi run test`, `pixi run build`, and all `pixi run example`
consumers. All four Fenwick test groups also passed at `-O3 --sanitize address`.
Validation ran in an isolated worktree without the ignored experiment or
reference sources. The compiler pin and Pixi lockfile remained unchanged.

See [frequency selection](blue1/frequency_fenwick.md) for checked nonnegative counts and inverse lookup.
