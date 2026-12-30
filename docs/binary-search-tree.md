# Binary search tree

`BinarySearchTree[T]` is an owning, unbalanced ordered set with unique keys.
It implements the basic BST material in CLRS, fourth edition, Chapter 12,
sections 12.1–12.3 ([publisher's contents](https://mitp-content-server.mit.edu/books/content/sectbyfn/books_pres_0/11599/4e_toc.pdf)).
The first version exposes membership, insertion, deletion, extrema, and sorted
snapshot traversal. It does not expose node handles or balancing operations.

The Mojo 1.1.0 collections index exposes a hash Set and a specialized interval
tree, but no general-purpose ordered BST set. The external implementation
reference is Boost.Intrusive `bstree`; see [provenance](references.md).

## Contract

`T` must conform to `Copyable & Deinitable & Comparable`. Its `<` operation must
provide a stable strict weak ordering. Two keys are equivalent when neither is
less than the other, even if `==` compares additional fields. Unordered values
such as floating-point NaNs are outside this precondition. Ordering-relevant
external state must not change while a key is stored.

| Operation | Behavior | Time |
|---|---|---|
| `BinarySearchTree[T]()` | Empty tree | O(1) |
| `len(tree)` | Unique key count | O(1) |
| `key in tree` | Membership by ordering equivalence | O(h) |
| `tree.insert(key)` | Consumes key; True if added, False if equivalent key exists; retains original on duplicates | O(h) search plus amortized O(1) append; O(n) individual buffer growth |
| `tree.remove(key)` | True if removed; False if absent | O(h) |
| `tree.minimum()`, `maximum()` | Owned copy; raises Error when empty | O(h) |
| `successor(key)`, `predecessor(key)` | Owned copy of the nearest strictly greater or smaller key, or None; key need not be stored | O(h) |
| `search(key)`, `delete(key)` | Textbook names for `in` and `remove` | Same as those |
| `tree.to_list()` | Independent ascending snapshot; empty List for empty tree | O(n) |
| `tree.copy()` | Independent copy with the same topology | O(n) |
| `tree.clear()` | Destroy all keys and release storage | O(n) |

Here `h` counts nodes on the longest root-to-leaf path, `n` is current key count,
and empty-tree operations cost O(1). Key comparison, copy, move and destruction
are assumed O(1); add their actual costs for expensive types. In particular,
string comparisons depend on string content. No logarithmic-height guarantee
is made: monotone insertion produces h = n and O(n²) total build time.

Key ownership follows Mojo value semantics. For a non-implicitly-copyable key,
pass `key.copy()` or transfer `key^` to insert. Queries borrow their argument.
Returned values are copies, so tree mutations invalidate no public handles.
The tree is not internally synchronized for concurrent mutation.

## Representation and correctness

Nodes are stored densely in a stdlib List and carry parent/left/right indices;
-1 is the missing-link sentinel. There are exactly n live nodes. Capacity may
retain the historical peak, as with a dynamic array; `clear` releases it.
No raw pointer ownership or recursive node destruction is required.

The ordering invariant is strict: every key in a left subtree precedes its
root, and every key in a right subtree follows it. Search and insertion follow
one descending path; insertion links only at its terminal empty child.

Deletion of a node with at most one child links that child to the old parent.
For two children, the least key in the right subtree replaces the deleted key;
that successor has no left child, reducing removal to the previous case. The
successor preserves the ordering against both subtrees.

To keep storage dense, deletion moves the final node into the unused slot and
repairs its parent's child link (or root) and its children's parent links. This
changes storage indices, not tree topology or key ordering, and costs O(1).
Search plus successor descent traverses at most O(h) edges.

Traversal descends left and walks successors via child/parent links. Each edge
is traversed a bounded number of times, so the full snapshot takes O(n) time
and O(n) output space with O(1) auxiliary space. Core searches, insertions,
deletions, clearing, and destruction use no recursive tree walk.

## Validation

Seven native tests cover empty trees, duplicates, absent removals, all deletion
shapes, ascending/descending chains of 2,048 keys, string ownership, copies,
ordering equivalence, and a custom non-implicitly-copyable key. Every pair of
insertion and deletion permutations for four keys is checked (576 pairs).
A further 3,000 deterministic mixed operations are checked against a Boolean
membership model, including complete sorted contents and extrema after each step.
Run `pixi run test-bst`; this is included in `pixi run test`.

A separate local comparison matched Boost.Intrusive over 3,335 operations,
including sorted and reverse-sorted insertion/deletion phases. It checks return
values, size, minimum, maximum, and full ascending contents after every operation.
This establishes semantic agreement for that trace, not a performance result.

The comparison's temporary Mojo runner is in
`experiments/bst-reference/tests/trace.mojo`; its C++ harness is in
`sources/bst-comparison/trace.cpp`. They and their outputs are intentionally
untracked. The following protocol supports reconstructing them after a clean
checkout:

1. Begin with an empty unique-key tree and unsigned 64-bit state `0x12345678`.
2. Repeat 3,000 times: update state with wrapping arithmetic
   `state = state * 6364136223846793005 + 1442695040888963407`.
   Key is `(state >> 32) % 67`; operation is `(state >> 16) % 3`:
   0 inserts, 1 removes, 2 checks membership.
3. Remove keys 0–66 ascending; insert them ascending; remove them descending;
   insert them descending; remove them ascending. Each phase has 67 operations.
4. After each operation output, on separate lines: Boolean result as 0/1, size,
   minimum and maximum if nonempty, every ascending key, then sentinel -1.
5. For Boost use `bstree<Node>` with `bs_set_base_hook<>`, a stable array of 67
   nodes, and `<` comparing integer keys. Check membership before insertion to
   avoid inserting an already-linked intrusive node; use `insert_unique` and
   erase by iterator. The tree must be destroyed before its node storage.

Local reproduction commands (after reconstructing the runners and pinned Boost
checkouts documented in references):

```sh
g++ -std=c++17 -O2 -Wall -Wextra -pedantic \
  -I sources/boost-intrusive/include -I sources/boost-config/include \
  -I sources/boost-move/include -I sources/boost-assert/include \
  sources/bst-comparison/trace.cpp -o sources/bst-comparison/trace
sources/bst-comparison/trace > experiments/bst-reference/boost.txt
pixi run mojo run -I src experiments/bst-reference/tests/trace.mojo \
  > experiments/bst-reference/mojo.txt
cmp experiments/bst-reference/boost.txt experiments/bst-reference/mojo.txt
```

Verified with Mojo 1.1.0 (`8189361e`) and GCC 16.2.1 (20260810), 2026-09-30.
Both outputs contained 123,159 lines with SHA-256
`1a4beb02b47cf5fc1b03a5752ce9a3f68d43ea96f1c5bfff6f69d12e170e7b9d`.
No speedup or allocation-performance claim is made; Boost's intrusive ownership
and Mojo's owning node buffer require a deliberate benchmark contract.
