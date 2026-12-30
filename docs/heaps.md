# Value heaps

| Heap | Module | Choose it for |
|---|---|---|
| `DAryHeap[T, arity=2, less]` | `d_ary_heap` | One queue, contiguous storage, bulk construction |
| `BinomialHeap[T, less]` | `binomial_heap` | Melds and key changes with worst-case logarithmic bounds |
| `FibonacciHeap[T, less]` | `fibonacci_heap` | Many `decrease_key` or `union` calls per extraction |
| `PairingHeap[T, less]` | `pairing_heap` | Fast melds without key changes |
| `SkewHeap[T, less]` | `skew_heap` | The simplest meldable heap |

Import just the one you need:

```mojo
from datastructures.binomial_heap import BinomialHeap

var jobs = BinomialHeap[Int]()
var job = jobs.insert(24)
jobs.decrease_key(job, 8)
print(jobs.extract_min())  # 8
```

`from datastructures import BinomialHeap` and `datastructures.heaps` also work.
All implement `PriorityHeap`, whose associated `Element` type lets native
algorithms share the value API.

## Scope and ordering

These are CPU scalar owning priority queues. `less(a,b)` means **a comes before
b**; its default is `<`, giving a min-heap. Supply a compile-time thin function
returning `b < a` for a max-heap. T implements Copyable, Deinitable and Comparable.
The comparator must be deterministic, nonmutating, nonthrowing, and a strict weak
ordering over all stored values. NaNs require a custom total-order policy.
Equivalent priorities retain every payload but have no stable removal order.
Copies of user values must have independent value semantics for heap-copy and
snapshot independence; the library cannot deep-copy user-managed shared state.

`BinomialHeap.insert` and `FibonacciHeap.insert` return a `HeapHandle` for
`decrease_key`, `delete` and `heap[handle]`. Handles survive `union` and
moves of the heap, never keep a value alive, and are rejected by any other
heap. Use a heap and its handles on one thread.
[AddressableFibonacciHeap](addressable-storage.md#addressable-priorities) stores
move-only values in one reusable arena and has no union.
[AddressablePairingHeap](pairing-handles.md) supports move-only values
and changes in both directions.
`IndexedPriorityQueue` supplies dense-ID priority updates.

## Public operations

| Operation | Ownership, empty behavior, preconditions |
|---|---|
| `Heap()` | Empty, O(1); d-ary arity must be at least 2, checked at compile time |
| `DAryHeap(values)` | Copy a borrowed List or immutable span, then bottom-up heapify; empty allowed |
| `len(heap)` | O(1) live count |
| `push(value)` | Take ownership; caller can explicitly pass `value.copy()`; duplicates allowed |
| `insert(value)` | As push. Binomial and Fibonacci heaps return a handle |
| `peek()`, `minimum()` | Independent top copy; empty raises Error without mutation |
| `peek_ref()` | Borrow the top read-only in O(1) on the built-in variants; empty raises Error |
| `pop()`, `extract_min()` | Transfer removed top; empty raises Error without mutation |
| `merge(other)`, `union(other)` | Mutably borrow two distinct heaps of the same specialization, move all donor values, empty donor; either may be empty |
| `decrease_key(handle, value)` | Binomial and Fibonacci. Replace with an equal or earlier value; a bad handle or later value raises before mutation |
| `delete(handle)` | Binomial and Fibonacci. Transfer the named value; a bad handle raises |
| `contains(handle)`, `heap[handle]` | Binomial and Fibonacci. Membership and read-only borrow |
| `copy()` | Independent storage and value copies, including a valid empty heap. Handles keep naming the original |
| `clear()` | Destroy owned values, release retained storage; repeatable when empty |
| `validate()` | Read-only structural diagnostic; raises Error for detected corruption |

Borrow checking disallows self-merge. Finish using a top borrow before
mutating, moving or destroying the heap. Owned results survive those operations.
Allocation failure follows stdlib List behavior.
Element copying, comparison, move and destruction costs are additional to the
unit-cost bounds below.

## Storage and bounds

Let n and m be the live receiver and donor counts. The bounds count one
comparison, move or fixed-size node allocation as constant work.

| Variant | insert | extract_min | union | decrease_key | delete |
|---|---|---|---|---|---|
| D-ary, d >= 2 | O(1+log_d(n+1)) | O(d(1+log_d(n+1))) | O(min(n+m, s log_d(n+m+1))), s = min(n,m) | | |
| Binomial | O(1) amortized, O(log(n+1)) worst | O(log(n+1)) | O(log(n+m+1)) | O(log(n+1)) | O(log(n+1)) |
| Fibonacci | O(1) | O(log(n+1)) amortized | O(1) | O(1) amortized | O(log(n+1)) amortized |
| Pairing, two-pass | O(1) | O(log(n+1)) amortized | O(1) | | |
| Skew | O(log(n+1)) amortized | O(log(n+1)) amortized | O(log(n+m+1)) amortized | | |

Unmarked entries hold in the worst case. Every amortized entry is O(n) worst,
or O(n+m) for union, except binomial insertion. D-ary insertion and union can also relocate
the buffer, amortized O(1) per value. Handle checks add O(alpha(g)) amortized
for g joined heaps, where alpha is the inverse Ackermann function.

`minimum` is O(1) for all. Copy, clear and validate are O(n+1). D-ary storage
follows the peak size until clear. Linked heaps own one allocation per live
value and release it on removal, so storage is O(n+1). A handle costs one more
allocation, kept until its last copy is gone. Copying and destroying a
heap use no call stack, even for a chain of n nodes.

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
  doubles tree size. Insertion is a binary increment, so n insertions make
  fewer than n links. Union adds two root lists by ascending degree, leaving
  one root per degree and O(log n) roots and height. decrease_key swaps values
  with parents and redirects their handles, leaving the shape unchanged.
- Fibonacci: insertion and union only append to the root list and compare one
  minimum. Extraction promotes the children and links equal-rank roots. A
  non-root is marked when it loses a child and cut when it loses another,
  so a degree-d node heads at least F(d+2) nodes. With potential roots + 2
  marks, links and cascading cuts spend previously accumulated potential.
- Pairing: link attaches the worse root as first child of the better root.
  Removal pairs siblings left-to-right, then folds pair winners right-to-left.
  Every link preserves heap order and every former child appears once. A root
  may have n-1 children, giving the O(n) worst-case pop. The logarithmic
  amortized bound is due to Fredman, Sedgewick, Sleator and Tarjan (1986).
- Skew: meld walks both right spines from the top, takes the better root each
  time and swaps its children. Order and membership follow by induction on
  the traversed path. The standard heavy-right-child potential pays for heavy
  right edges when swaps make them left edges; only logarithmically many
  light edges remain uncharged.

`validate` checks reachability, order, counts, the cached minimum, handle
targets, binomial degrees and Fibonacci marks and root tails. It is a
diagnostic for library invariants, not a promise to recover arbitrary memory
corruption.

## Stdlib overlap and validation

Inspected pinned Mojo 1.1.0 (`8189361e`) and matching stdlib sources:
`collections/binary_heap.mojo`, `list.mojo`, `optional.mojo`, and collection
exports. Stdlib BinaryHeap is a List-backed binary **max**-heap with borrowed
peek and abort-on-empty operations. The new d-ary heap adds compile-time arity
and ordering, copying peek, Error-on-empty behavior and bottom-up construction.
The linked heaps allocate nodes individually and confine raw links to one
module, as stdlib LinkedList does. Neither API duplication nor these differences imply speed.

`pixi run test-heaps` exercises all public specializations against an independent
linear-scan multiset model: 2,400 mixed steps per configuration, min/max ordering,
arities 2/3/4/8, owned strings, copies, clear/reuse, merges of sparse donor arenas,
empty failures and 4,096-element ascending/descending shapes. Separate payload
tests check equivalent-priority multiplicity, owned List[String] contents and
snapshot independence. D-ary heapify covers sizes 0..129, incomplete levels and
arity 1,000,000. `pixi run test-heap-handles` checks every textbook operation
against a dictionary model, handles across unions and copies, comparison
counts for melds of up to 16,382 values, and million-node chains. Local compiler-negative checks reject arities 0 and 1 and self-merge.
The [Boost protocol](references.md#boostheap-five-value-heap-variants) compares
full ordered contents after each operation. No comparative performance claim
is made. Run `pixi run example-heaps` for the public API example.
