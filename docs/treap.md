# Owning treap ordered set

`Treap[T, priority]` is a CPU scalar, pure Mojo 1.1.0 ordered set. It follows the
owning API of BinarySearchTree: insert, remove, membership, extrema, snapshots,
copy, move and clear. It uses BST key order and min-heap priority order, with
iterative rotations and dense List storage. No performance advantage is claimed.

## Contract

`T` is Copyable, Deinitable and Comparable. Its `<` must be a pure strict weak
ordering; equivalent keys compare neither way. Equality is not used for set
identity. Unordered floating-point NaNs violate this precondition. Keys cannot
be mutated through the public API. Copies have the independence provided by T's
copy semantics. Costs assume constant-time element and priority operations;
allocator latency is excluded. Let n be live size, h current height and C retained
List capacity. Empty operations cost O(1).

| Operation | Behavior | Time |
|---|---|---|
| `Treap[T](seed=0)` | Empty; every UInt64 seed valid | O(1) |
| `len(tree)` | Live unique count, zero when empty | O(1) |
| `key in tree` | Read-only equivalent-key membership; empty is False | O(h+1) |
| `insert(key)` | Consume key; True if new; False preserves existing representative and RNG state | O(h+1) tree work plus amortized O(1) append; a growth can cost O(n+1) |
| `remove(key)` | Destroy equivalent key; True if removed; absent/empty is False | O(h+1), no allocation |
| `minimum()`, `maximum()` | Owned copy; empty raises Error without mutation | O(h+1) |
| `successor(key)`, `predecessor(key)` | Owned copy of the nearest strictly greater or smaller key, or None; key need not be stored | O(h+1) |
| `search(key)`, `delete(key)` | Textbook names for `in` and `remove` | Same as those |
| `to_list()` | Owned ascending snapshot; empty list if empty | O(n+1) time/output; O(1) extra space |
| `copy()` | Copy keys, topology, priorities and RNG state; independent future mutations | O(C+n+1) including capacity allocation |
| `tree^` | Consume source, transfer storage and RNG state | O(1) |
| `clear()` | Destroy all keys and release capacity; preserve RNG state; empty valid | O(n+1) |

Assignment additionally destroys the previous destination. Live nodes occupy
O(n+1) space; allocated storage is O(C+1) and can retain historical peak size.
Removal compacts the last live node into the vacated slot without shrinking
capacity. All operations and destruction avoid recursion. Search/update uses
O(1) auxiliary space. No references or node handles escape, so tree mutations
cannot invalidate returned snapshots. Allocation failure follows stdlib List;
there is no internal synchronization.

## Seed, priorities and ties

On each **successful** insertion, advance UInt64 state by
`0x9E3779B97F4A7C15` modulo 2^64, then call the compile-time `priority(state)`
function. Default is this fully specified SplitMix64 finalizer:

```
z = (state xor (state >> 30)) * 0xBF58476D1CE4E5B9
z = (z xor (z >> 27)) * 0x94D049BB133111EB
priority = z xor (z >> 31)
```

Both products wrap modulo 2^64. Priorities compare as unsigned values, smaller
first. Equal priorities break ties by the key's `<`, making heap ranks strict
among unique keys. Neither arena indices nor payload equality break ties.
Duplicate insertions, removals, queries and clear do not advance the stream.
Reinsertion after removal gets a new priority. Construct a new tree to restart
from a seed; copying preserves the current stream position. Seed zero's first
two priorities are `0xE220A8397B1DCDAF`, `0x6E789E6AA1B965F4`.

The optional `priority: def(UInt64) thin -> UInt64` parameter must be pure and
total; constant-time evaluation is assumed for the bounds. It permits alternative
policies and intentional collisions. A constant function is legal and can create
a chain. Default priorities are deterministic pseudorandom values, not independent
random samples or a security boundary. No logarithmic guarantee is made for a
fixed seed, an arbitrary custom policy, or adversarially chosen inputs.

## Invariants, correctness and bounds

CLRS, *Introduction to Algorithms*, **fourth edition**, Chapter 12 supplies BST
search and ordered traversal, §13.2 supplies rotations, and Chapter 5 supplies
the probabilistic-analysis foundation for the conditional expected bound below.
This is not a claim that CLRS directly implements this API. The inspected
Boost.Intrusive treap is the external design/comparison target; see [pinned sources and procedure](references.md#treap).

Every live slot is reachable exactly once from the root. Root parent is -1;
child/parent links agree. Left subtree keys strictly precede a node, and right
subtree keys strictly follow it. Every parent precedes its children under
lexicographic `(priority, key)` order.

Insertion first performs ordinary unique BST insertion. Only the new node's
ancestor path can violate heap order. Rotating it above each earlier parent
preserves in-order keys and repairs that heap edge, terminating at a valid parent
or root. Each rotation costs O(1), and there are at most h rotations.

Deletion rotates the earlier-ranked child above the victim until it is a leaf.
At each step this chooses the correct root for the merge of the victim's left
and right subtrees. Only edges involving the doomed victim may temporarily
violate heap order. Removing the leaf completes that merge. The rotations follow
the right boundary of the original left subtree and left boundary of the
original right subtree, totaling O(h+1). Moving the final arena slot into the
hole repairs its parent/root and child backlinks in O(1); its key and priority
stay together. This avoids changing a successor's priority by copying only its key.

The unique tree for a set of strict heap ranks is the BST obtained by inserting
keys in increasing rank order. If ranks are a uniform random permutation
independent of keys and operation choices, the random-BST ancestor analysis gives
O(log(n+1)) expected search/update tree work. Independent continuous random
priorities induce this model. Finite priorities with key-based collision ties,
deterministic pseudorandom streams and adaptive inputs do not automatically meet
it. Worst-case height and operation time are O(n+1). Buffer growth adds amortized
allocation work separately. Sorted snapshots use parent links to visit each edge
at most twice, O(n+1), without recursion or a stack.

## Stdlib overlap and validation

The installed 1.1.0 distribution contains compiled stdlib. Inspection of matching
Modular revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`,
`Mojo/stdlib/std/collections/__init__.mojo` and `list.mojo`, found no exported
treap. List supplies owning storage, geometric append, nonshrinking end-pop, and
copy preserving capacity. The stdlib interval tree has a distinct interval API.
The [current manual](https://mojolang.org/docs/manual/metaprogramming/) and
[conceptual article](https://www.modular.com/blog/metaprogramming) informed generic
parameters; the pinned compiler validates the actual syntax.

Native tests integrate into `pixi run test` and need no ignored files. They cover
all 24 insertion orders crossed with all 24 deletion orders on four keys,
3,000 deterministic operations against a Boolean-list membership model, sorted
and reverse inputs, several seeds, repeated root deletion, constant-priority
2,048-node chains, compaction, empty errors, duplicate representatives, integer
limits, String payloads, copy/move and snapshot independence. An independent
iterative auditor checks reachability, backlinks, global BST order and heap order.
Tests also fix initial stream values, seed overflow, duplicate stream preservation,
and stream continuation after clear. Default, constant and identity policies are
compiled. The pinned Boost comparison covers default seeds zero and UInt64.MAX
and a constant-priority policy, including original payload preservation.

```sh
pixi run fmt
pixi run test
pixi run build
pixi run example-treap
mkdir -p profiling/treap
pixi run mojo build -O3 --sanitize address -I src tests/test_treap.mojo \
  -o profiling/treap/tests-asan
profiling/treap/tests-asan
```

No timings, SIMD optimization or external performance comparison are reported.

Validation on 2026-09-30 with Mojo 1.1.0 (`8189361e`): all 11 native treap
test groups passed normally and at `-O3 --sanitize address`. Formatting, the full
`pixi run test` suite, package build and treap example passed. The Boost trace
matched all 12,000 operations; source/archive verification is recorded in
[references](references.md#treap). Local logs are under `profiling/treap/`.
