# Scalar heap variants

`DAryHeap[T, arity=2, less]`, `BinomialHeap[T, less]`,
`FibonacciHeap[T, less]`, `PairingHeap[T, less]`, and `SkewHeap[T, less]`
are exported from `datastructures`. All implement `PriorityHeap`, whose
associated `Element` type lets native algorithms share the value API.
The four node heaps are named compile-time specializations of a private engine;
there is no runtime algorithm selector. D-ary storage is a separate implementation.

## Scope and ordering

These are CPU scalar owning priority queues. `less(a,b)` means **a comes before
b**; its default is `<`, giving a min-heap. Supply a compile-time thin function
returning `b < a` for a max-heap. T implements Copyable, Deinitable and Comparable.
The comparator must be deterministic, nonmutating, nonthrowing, and a strict weak
ordering over all stored values. NaNs require a custom total-order policy.
Equivalent priorities retain every payload but have no stable removal order.
Copies of user values must have independent value semantics for heap-copy and
snapshot independence; the library cannot deep-copy user-managed shared state.

The Fibonacci implementation deliberately exposes the **non-addressable subset**:
lazy root insertion and extract-min consolidation. There are no decrease-key,
cascading cuts, marks, arbitrary erasure, handles, references, iterators, or
intrusive ownership in this release. Without cuts its trees remain binomial.
This supplies five algorithm families at the value-queue level, not Boost API
parity, nor the full capability set usually sought from an addressable Fibonacci
heap. The existing IndexedPriorityQueue supplies dense-ID priority updates.

## Public operations

| Operation | Ownership, empty behavior, preconditions |
|---|---|
| `Heap()` | Empty, O(1); d-ary arity must be at least 2, checked at compile time |
| `DAryHeap(values)` | Copy a borrowed List or immutable span, then bottom-up heapify; empty allowed |
| `len(heap)` | O(1) live count |
| `push(value)` | Take ownership; caller can explicitly pass `value.copy()`; duplicates allowed |
| `peek()` | Independent top copy; empty raises Error without mutation |
| `peek_ref()` | Borrow the top read-only in O(1) on the built-in variants; empty raises Error |
| `pop()` | Transfer removed top; empty raises Error without mutation |
| `merge(other)` | Mutably borrow two distinct heaps of the same specialization, move all donor values, empty donor; either may be empty |
| `copy()` | Independent storage and value copies, including a valid empty heap |
| `clear()` | Destroy owned values, release retained storage; repeatable when empty |
| `validate()` | Read-only structural diagnostic; raises Error for detected corruption |

Borrow checking disallows self-merge. Finish using a top borrow before
mutating, moving or destroying the heap. Owned results survive those operations.
Allocation failure follows stdlib List behavior.
Element copying, comparison, move and destruction costs are additional to the
unit-cost bounds below.

## Storage and bounds

Let n and m be live receiver/donor counts; H and J their retained arena slot
counts. D-ary retains its List capacity C until clear; C tracks historical peak
size rather than current n. Node heaps own List nodes with Optional payloads,
integer links, and a reusable free-slot list. H tracks the peak live size since
clear (including received live nodes), up to constant-factor List capacity.
Pop immediately transfers the removed payload; vacant slots do not retain T.
Merge transfers only live donor nodes into reused/new receiver slots using an
O(J) remapping table, then releases the donor's storage. No foreign code or raw
owning pointers are involved. Destruction is iterative through flat Lists even
for a tree of linear height.

The table separates **heap work** from arena/buffer allocation:

| Variant | push heap work | pop heap work | merge heap work after transfer |
|---|---|---|---|
| D-ary, d >= 2 | O(1+log_d(n+1)) worst | O(d(1+log_d(n+1))) worst | O(n+m) bottom-up heapify |
| Binomial | O(log(n+1)) worst | O(log(n+1)) worst | O(log(n+m+1)) worst |
| Fibonacci subset | O(1) worst | O(n) worst, O(log(n+1)) amortized | O(1) worst |
| Pairing, two-pass | O(1) worst | O(n) worst; no stronger amortized bound claimed here | O(1) worst |
| Skew | O(n) worst, O(log(n+1)) amortized | O(n) worst, O(log(n+1)) amortized | O(n+m) worst, O(log(n+m+1)) amortized |

Use 1+log(n+1) where necessary for empty/singleton constant work. D-ary child
scans visit at most min(d,n) values per level; the displayed bound is an upper
bound even when d > n. Bottom-up construction/merge is O(n)/O(n+m), including
variable d: summing the child scans across node heights gives a geometric sum.

D-ary push may relocate O(n) values on growth, amortized O(1) extra work; pop
never shrinks. Its merge may relocate O(n+m) values; an empty donor is O(1).
D-ary peek is O(1), copy O(n), clear O(n+1), validate O(n), storage O(C).

For node heaps, push growth or pop's free-list growth can cost O(H+1) worst,
O(1) amortized per added slot/free index under stdlib geometric growth. Peek is
O(1); copy, clear and validate are O(H+1), with O(H) extra diagnostic/copy space.
A **whole public merge is not constant-time**: add O(J+1) remapping, moving and
donor destruction, plus O(H+m) receiver relocation in a worst-case growth event,
to the final column. Receiver growth is amortized O(1) per transferred node.
This storage choice does not provide Boost's pointer-splice meld bounds.
A logically empty donor with retained slots still costs O(J+1) to release.

Transient algorithm scratch: O(log(n+1)) ranks for binomial/Fibonacci
consolidation, O(n) indices for pairing passes or a worst-case skew path.
Skew scratch costs are included in path length, with geometric List allocation.
All retained storage is O(H+1); copy/clear never recurse on tree shape.

## Invariants and correctness

The curriculum starts with CLRS, *Introduction to Algorithms*, **third edition**,
Chapter 6 (heaps and Problem 6-2 d-ary heaps) and Chapter 19 (Fibonacci heaps).
Boost.Heap supplies the external designs for all five; pairing and skew are
extensions beyond these CLRS chapters. See the [pinned sources](references.md#boostheap-five-value-heap-variants).

- D-ary: parent index `(i-1)//d`; each parent precedes or ties every child.
  Push repairs only the ancestor path; pop swaps out the root and repairs only
  a descendant path. The best child preserves order with all unchosen children.
  Internal-node guards precede child-index multiplication, avoiding overflow.
- Binomial: each degree-r tree has child degrees r-1 through 0 and 2^r nodes.
  Linking two equal-rank roots under the better root preserves ordering and
  doubles tree size. Consolidation acts like binary carries, leaving one root
  per degree and O(log n) roots/height. Push, pop and merge scan only these
  logarithmic root lists and rank tables. The cached top is their minimum.
- Fibonacci subset: insertion appends a singleton root and updates the cached
  minimum without consolidation. Pop removes that minimum, promotes its children
  and links equal-rank roots. The same binomial rank invariant bounds rank by
  log n. With potential proportional to root count, links spend previously
  accumulated potential; extract-min has amortized O(log n) heap work although
  a single extraction after n pushes scans O(n) roots. No decrease-key bound is
  claimed because that operation is absent.
- Pairing: link attaches the worse root as first child of the better root.
  Removal pairs siblings left-to-right, then folds pair winners right-to-left.
  Every link preserves heap order and every former child appears once. A root
  may have n-1 children, giving the stated O(n) worst-case pop bound. Boost
  1.85 instead repeatedly pairs lists; semantic equality does not imply an
  identical pairing schedule or amortized analysis.
- Skew: meld chooses the better root, melds its right subtree with the other
  heap, then swaps children. An explicit stack implements this recurrence.
  Order and membership follow by induction on the traversed path. Worst paths
  are linear. The standard heavy-right-child potential (right subtree larger
  than half the node's subtree) pays for heavy right edges when swaps make them
  left edges; only logarithmically many light edges remain uncharged, yielding
  the stated amortized path bounds. Arena remapping is outside this argument.

All node heaps additionally require every live slot to be reachable exactly
once, every vacant slot to occur exactly once in the free list, and cached
size/minimum to agree. validate checks these, child counts, binomial child
ranks, canonical binomial roots, and root tails. It is a diagnostic for library
invariants, not a promise to recover arbitrary memory corruption.

## Stdlib overlap and validation

Inspected pinned Mojo 1.1.0 (`8189361e`) and matching stdlib sources:
`collections/binary_heap.mojo`, `list.mojo`, `optional.mojo`, and collection
exports. Stdlib BinaryHeap is a List-backed binary **max**-heap with borrowed
peek and abort-on-empty operations. The new d-ary heap adds compile-time arity
and ordering, copying peek, Error-on-empty behavior and bottom-up construction.
The node algorithms use List ownership and Optional.take rather than foreign
runtime dependencies. Neither API duplication nor these differences imply speed.

`pixi run test-heaps` exercises all public specializations against an independent
linear-scan multiset model: 2,400 mixed steps per configuration, min/max ordering,
arities 2/3/4/8, owned strings, copies, clear/reuse, merges of sparse donor arenas,
empty failures and 4,096-element ascending/descending shapes. Separate payload
tests check equivalent-priority multiplicity, owned List[String] contents and
snapshot independence. D-ary heapify covers sizes 0..129, incomplete levels and
arity 1,000,000. Local compiler-negative checks reject arities 0 and 1 and self-merge.
The [Boost protocol](references.md#boostheap-five-value-heap-variants) compares
full ordered contents after each operation. No comparative performance claim
is made. Run `pixi run example-heaps` for the public API example.
