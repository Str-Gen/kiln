# D81 · Compressed byte radix map

[Example](../../examples/radix_map.mojo) · [Native contracts](../../tests/test_radix_map.mojo)

`RadixMap[T]()` starts empty with a permanent root. Keys are
arbitrary bytes, including empty and invalid UTF-8. Borrow keys
and prefixes from List or immutable Span for the duration of a
call. Each inserted key is owned by the map. Values require
Copyable and Deinitable.

* `insert(key,value)` consumes the value and returns true for
  a new key. A duplicate drops the incoming value and preserves
  the stored one. `erase(key)` returns true exactly on removal
  and releases the stored value. `clear()` releases the arena.
* `len(t)` counts distinct keys. `key in t` tests exact
  membership. `get(key)` copies the value as an Optional.
  `borrow_value(key)` returns a reference, mutable on a mutable
  map, or raises on a miss. End the borrow before structurally
  editing, moving or destroying the owner.
* `longest_prefix_length(key)` gives the byte length of the
  longest stored prefix including the key itself, zero for
  a matching empty key and None when none matched.
* `keys_with_prefix(prefix)` returns detached full keys sorted
  by unsigned bytes, shorter prefix before extensions. Empty
  prefix includes every key. An absent prefix gives an empty
  List. Prefixes ending inside an edge are valid.
* `minimum()` and `maximum()` copy the first or last
  `MapEntry(key, value)` in unsigned byte order and raise on an
  empty map. `successor(key)` and `predecessor(key)` copy the
  nearest entry strictly after or before the key, or return
  None. The key need not be stored.
* `search` and `delete` are textbook names for `get` and
  `erase`.

## Compressed representation

Apply the rooted-tree representation of CLRS fourth edition
chapter 10 to ordered byte labels. Store the root at slot zero
in an owned List arena. Every other live node has a nonempty
incoming label, a parent and a place in its parent's child
list. Siblings have strictly increasing first bytes. The
concatenation on the root path gives the unique prefix.
A terminal holds exactly one value. A nonterminal other than
the root has at least two children. Unused slots contain no
edges or values and form a separate free list.

Search follows the only compatible first byte and consumes a
whole label at a time. A prefix ending inside a matching edge
selects its whole subtree. An exact match additionally needs a
terminal at an edge boundary. Remembering the last terminal
passed gives the longest stored prefix. Preorder traversal visits
a key before longer keys sharing it. Sorted siblings give the
remaining lexicographic comparisons. Parent links both delimit
the walk and allow reconstruction of each result in reverse
edge order into a List of exactly its required size.

Insertion marks an existing node, attaches one leaf, or splits
one edge at a nonempty common prefix. In the last case the
old suffix stays above its original children. The prefix
becomes a terminal or a branch with two distinct next bytes.
Check space for at most two missing slots before touching links.
Exhausting representable arena bytes raises without changing
the map. A leaf deletion can reduce its parent's degree by one.
Deleting an internal terminal can expose one unary nonterminal.
In either case replacing that one node by its only child with
the concatenated label restores compression without changing
any further ancestor's degree. The merged length fits because
it occurs in an existing key. Recycle the vacated slots.

## Costs and checks

Let L be input length, H the high-water slot count and B live
label bytes. Assuming fixed-size payload operations, count and
empty construction are O(1). Exact, borrowed and longest-prefix
queries cost O(1+L) with constant space. At most 256 siblings
are inspected per step. Insertion and erasure cost O(1+L)
amortized. Subtrees and their values are never copied to split
or compress an incoming edge.

A split cuts a prefix of the inserted key off an edge whose rest
can be much longer than L, and a merge puts it back. Each label
therefore sits behind a gap in its buffer. A split copies the cut
prefix and widens the gap. A merge writes the collapsed label,
which is part of the erased key, into the gap. Rebuild a buffer
with a gap as long as its m live bytes when a prefix does not fit
or when the buffer exceeds 4m+16 bytes. Before the next rebuild,
splits and merges have to move at least a quarter of the buffer,
so rebuilds are amortized against L. Creating a label pays for
its first rebuild. Buffers keep storage in O(B+H).

One call can still take O(1+L+S) time and space when it rebuilds a
label with S live bytes, and an insertion O(H) more when the arena
grows. An O(L) worst case for erasure is possible by pointing all
edges into full copies of live keys. That stores every shared
prefix once per key and is not used here. The
[timings](horizon.md#d81) predate the gaps.

Let R be the length of a returned key and A at most 256 the
largest number of children of a node. In the worst case the
minimum costs O(1+R), the maximum O(A(1+R)), the successor
O(A(1+L)+R) and the predecessor O(A(1+L+R)), plus the value
copy. The factor A comes from walking a sibling chain. Only
branching nodes pay it, not every byte of a label.

A subtree with K keys has O(1+K) nodes since all nonterminal
branch points except possibly its root have degree at least
two. Enumeration costs O(1+L+K+output bytes), constant traversal
state plus the returned Lists. Storage and map copy are
O(1+H+B) plus payloads, with independent labels and copied
values. Clear and destruction scan O(1+H) entries plus cleanup.
Allocation must succeed. The fixed alphabet bounds sibling
work, but long labels and dense sibling chains remain practical
costs. No vector path is assumed for these variable walks.

Eight native cases compare ByteTrie queries and deletion,
including 720 insertion orders with aligned erasures and 4,096
seeded operations (8101). Cut a 3,000-byte edge near its front,
near its end and at random with 6,000 short edits, and bound every
label buffer. Compare neighbors of stored and absent keys with a
scan of all keys. Check arity, parent links, sibling
ordering, reachability and every free slot. Include all 256
first-byte alternatives below a shared prefix, a 65,537-byte
label, 2,048 nested prefix levels, nested Optional payloads,
detached copies, mutable borrowed values and counted releases.
The pinned stdlib supplies List, Span and Optional. It does
not supply this compressed map.
