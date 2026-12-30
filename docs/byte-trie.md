# Byte trie

`ByteTrie[T]` is a CPU scalar, uncompressed map from sequences of `UInt8` to
owning `Copyable & Deinitable` values. It follows the prefix-tree idea in CLRS,
*Introduction to Algorithms*, **fourth edition, Problem 12-2 (Radix trees)**:
a root-to-node path spells a key and a terminal marker distinguishes stored
keys from mere prefixes. Here edges carry bytes instead of bits. No textbook
implementation is copied. Compression, Unicode normalization, collation,
SIMD, stable handles and lazy iterators are outside this baseline.

## API and ownership

Import `ByteTrie` from `datastructures`. Keys and prefixes are borrowed
`List[UInt8]` inputs and read-only byte spans; all 256 byte values, embedded zeros, invalid UTF-8 and
empty keys are valid. There are no ordering or encoding preconditions.
The example passes UTF-8 byte views directly with `StringSpan.as_bytes()`. Equality, ordering and returned lengths always refer to bytes.

- `ByteTrie[T]()` creates an empty map; `len(trie)` counts terminal keys.
- `insert(key, value)` consumes the value and returns True only for a new key.
  Duplicates preserve the first value and destroy the unused argument.
- `key in trie` checks exact membership without mutation.
- `get(key)` returns an independent `Optional[T]` copy; None means absent.
  A path existing for a longer key does not imply exact membership.
- `borrow_value(key)` returns a reference in O(L+1) and raises for absent keys.
  A mutable trie permits value updates. End the borrow before structurally
  mutating, moving, or destroying the trie.
- `erase(key)` returns True only if it removed a stored value. It destroys
  that value and prunes only the now-unused suffix. Missing keys return False.
- `keys_with_prefix(prefix)` returns independent full byte keys in unsigned
  lexicographic order. A stored prefix appears before its extensions. An empty
  prefix enumerates the whole map, including the empty key if stored; a missing
  prefix returns an empty list. Values are not copied by enumeration.
- `longest_prefix_length(key)` returns the byte length of the longest stored
  prefix, or None. Zero is a successful match when the empty key is stored.
- `minimum()` and `maximum()` copy the first or last `MapEntry(key, value)` in
  unsigned byte order and raise on an empty map. `successor(key)` and
  `predecessor(key)` copy the nearest entry strictly after or before the key, or
  return None. The key need not be stored.
- `search` and `delete` are textbook names for `get` and `erase`.
- `clear()` destroys values and releases the arena, leaving an empty reusable
  root. Repeated clear is valid. `.copy()` is deep with respect to owning
  fields; moves transfer storage.

Mutating inputs after insertion cannot change stored keys. Owned results
survive mutation, clear, and destruction of the trie. All empty-map queries
follow the absent-result rules above. There is no insert-or-assign operation.

## Representation and invariants

One safe owning stdlib List holds node records. Each record has a byte label,
parent index, first-child index, next-sibling index and optional value. Index
zero is a permanent root representing the empty prefix; -1 means no link.
Children form strictly increasing sibling chains with unique byte labels.
This sparse representation stores one record per distinct live nonempty
prefix, plus the root, rather than reserving 256 child slots per node. Child
lookup scans at most **256** siblings. This is a fixed-alphabet bound, not a
claim of one array access per byte or of superior measured performance.

Every reachable nonroot node has exactly one parent and is either terminal
or has a terminal descendant. Optional presence is the terminal marker,
including when `T` itself is an Optional. `_size` counts those markers.
Erasing a leaf unlinks it from its parent's sibling chain; pruning stops at
an ancestor that is terminal, has another child, or is the root. Freed nodes
have no value or children and belong to a disjoint free list using their
sibling field. Insert reuses that list before appending. Every arena slot is
exactly one of reachable or free. Arena indices are private and never escape.

Lookup follows exactly one edge per byte; by the unique-child invariant the
result represents exactly the queried prefix. Insertion adds only missing
edges in sorted order, then sets a previously absent terminal marker. Erase
cannot remove another key because it prunes only nonterminal leaves.
Enumeration performs iterative depth-first preorder, emitting only terminals:
ascending children and prefix-before-extension order prove lexicographic
output. Longest-prefix lookup remembers the deepest terminal on the unique
query path. These invariants justify each operation independently of timing.
All walks, pruning, copies and destruction avoid recursion on key depth.

## Bounds

Let L be input key length, P prefix length, V nodes visited in the matching
subtree (including its root), K returned keys, B the sum of returned full key
lengths, D the longest matching full key length, H the historical high-water
number of arena slots and C its retained capacity. Allocator latency and
nonconstant value copy/move/destruction costs are additional.

| Operation | Time | Temporary space excluding returned data |
|---|---|---|
| Constructor / length | O(1) worst case | O(1) |
| Membership / get / longest prefix | O(L+1) worst case | O(1) |
| Insert | O(L+1) amortized; O(H+L+1) worst case | O(H+L+1) during arena growth |
| Erase | O(L+1) worst case | O(1) |
| Minimum | O(R+1) worst case | O(1) |
| Maximum | O(A(R+1)) worst case | O(1) |
| Successor | O(A(L+1)+R) worst case | O(1) |
| Predecessor | O(A(L+R+1)) worst case | O(1) |
| Prefix enumeration | O(P+V+B+K+1) | O(D+1), or O(1) if prefix absent |
| Clear / destruction | O(H+1) plus live value destruction | O(1) |
| Copy | O(C+1) plus live value copies | O(C+1) destination storage |
| Move | O(1) | O(1) |

Here R is the length of the returned key and A the largest number of children
of a node, at most 256. The value copy is extra. Both neighbor searches follow
the search path once. The successor starts at the deepest later sibling and then
takes first children, because every leaf is terminal. The predecessor is the
last stored prefix or the end of the last earlier sibling's subtree, whichever
is deeper. Finding a last child scans the sibling chain.

Each lookup/insertion/pruning step scans at most the fixed alphabet size;
with variable alphabet A the traversal bounds would be O(A L+1).
Insertion creates at most L nodes. List doubles capacity on growth, yielding
amortized O(1) append per node; an individual growth relocates O(H) records.
Recycling does not increase H and erase never shifts or shrinks the arena.
Thus insertion's bound is amortized, not worst-case O(L).

Retained metadata uses O(C+1) space plus live value storage, even after every
key is erased. `clear()` releases it. H equals one plus a historical maximum
of simultaneously live nonroot prefixes, because freed slots are reused
first; C grows geometrically with H. The live tree has at most one plus the
sum of stored key lengths nodes. Stdlib copying preserves List capacity, so
copy's conservative bound uses C even when few values remain.

Enumeration uses one mutable byte path and an explicit traversal stack. Each
subtree node/edge is visited a constant number of times; bytes are copied only
when emitting a full key. Each emitted key has O(its length+1) storage, even
if traversal previously reached a much deeper sibling. Output storage is
O(B+K+1). There is no repeated full-path copying at every internal node.

## Stdlib, references and validation

The installed compiler is Mojo **1.1.0 (8189361e)**. The pinned 1.1.0 source
inspection covers collections exports, List growth/copy/destruction, Optional
and String byte views; see [reference provenance](references.md#byte-trie).
List and Optional are the ownership building blocks. Dict/Set provide exact
associative lookup but the inspected exports contain no trie or prefix API.
No suitable Boost trie counterpart has been identified; external comparison
is deferred. No speedup or performance measurement is claimed.

Run `pixi run test-byte-trie`, `pixi run example-byte-trie`, `pixi run fmt`,
`pixi run test` and `pixi run build`. Durable native tests check empty keys,
duplicate value preservation, prefix terminals, pruning and slot reuse,
all 256 outgoing bytes, invalid UTF-8/zero bytes, generic String and owning
List and Optional values, copies/moves/snapshots, clear, output storage after
a deep sibling, oversized input capacity and 10000-byte paths. Seed 20261005
drives 3000 updates against an independent linear model, checking exact
lookups, values, lexicographic enumeration and longest prefixes over every
key of length 0–3 in a three-byte alphabet. Structural audits check sorted
children, parents, terminal count, absence of dead leaves and a disjoint,
exhaustive live/free partition. Tests require no ignored reference files.
