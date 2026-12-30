# HashMap batches

These operations use [HashMap](scalar-hash-containers.md), including
its [SIMD probing](hash-probing.md), unchanged hash and equality
laws and copy semantics. Use CLRS fourth edition §11.4 for open
addressing with deletion markers. Provide equal, stable hashes for
equivalent keys. Batch inputs are borrowed. End all interior borrows
before modifying a map. An update can relocate any resident.

## F249 · Insert absent rows

[Example](../examples/hash_insert_range.mojo) · [Tests](../tests/test_hash_insert_range.mojo)

`table.insert_range(rows)` visits a read-only span of
`HashEntry[K,V]` in order. Return the number of new keys. On an
absent key copy the pair into the map. A hit makes no copies and
preserves the original representative and value. The earliest
new representative wins, including within a single call.
`insert(key, value)` still replaces a value on a hit. Empty
input returns zero even on a lazy table.

Each probe prefers a live match over an earlier deletion marker.
Only a miss can grow or rebuild the table. After any such rebuild
probe again with the same digest. This preserves the first pair for
each key in the processed prefix. The map grows with the number of
distinct insertions. Duplicate-heavy input alone never reserves
space for every row.

Before changes require enough representable slots for every offered
key to be new, even when some will collide. Reject an unrepresentable
upper bound before processing any record. As with ordinary insertion,
allocation follows List and the element and hashing operations must
not raise.

For m input pairs expect O(1+m) amortized work with well-distributed
hashes and the normal load bounds. Individual calls also pay for
any growth or cleanup. For an initial capacity C and final capacity
D, each probe inspects at most D slots. Capacity doubling sums to
O(D) slots. With no intervening deletion there can be at most one
additional cleanup. Worst-case total O(1+mD+D²) includes adversarial
reinsertion during rebuilds, or O(1+mD) without a rebuild.
Scratch is O(1) plus O(C+D) temporary slots during a rebuild.
Add actual hash, equality and element lifecycle costs.

## F250 · Resolve duplicates in input order

[Example](../examples/hash_duplicates.mojo) · [Tests](../tests/test_hash_duplicates.mojo)

`insert_or_assign_range(rows)` gives each key its last supplied value.
The first representative key remains in place. Copy a complete row on
a miss and just the value on a hit. For aggregation, call
`insert_range(rows, on_duplicate=combine)`. Define a nonthrowing
`combine(key: K, mut current: V, row: HashEntry[K,V])`. The inputs
are the original representative key, its mutable value and the
incoming borrowed row. Do not retain these borrows, alter a key or
reenter the map. The callback may update external state.

Both operations return the number of new keys and have the same
empty, preflight, ownership and complexity rules as F249. Add one
callback or assignment per hit. A miss copies its row without invoking
combine. After each row the table equals a sequential left fold of
the processed prefix. No associativity or commutativity is required.
A SIMD probe only locates a key. Callbacks run exactly once per hit
in input order, even when other rows trigger a rebuild.

## F251 · Merge without copying

[Example](../examples/hash_merge.mojo) · [Tests](../tests/test_hash_merge.mojo)

`target.merge(source)` requires distinct mutable maps with the same
key and value types. Hash functions and probe widths may differ.
Return the number of source entries moved into the target. Conflicts
retain both original entries in their respective maps. An empty
source returns zero in O(1), even when it has a large reservation.
Apply the F249 representability check before either map changes.

For each live source slot, hash its key using the target policy.
Find a valid target vacancy before taking the source entry. On a
miss transfer the whole pair and leave a deletion marker behind.
The source stays at its original capacity. Its slot scan can never
skip or revisit an entry since no survivor changes position. The
target may grow or clean its own markers. No payload is copied.
End all borrows into either table before merging.

For source capacity S with m live entries, add O(S) work for the
source scan to the insertion bounds in F249. Thus a nonempty merge
takes expected O(S) amortized time with well-distributed hashes.
A single merge may additionally rebuild the target. Use O(1) scratch
outside those rebuilds. The source retains its deletion markers
and future insertions may reuse or clean them.

## F252 · Read bounded pages

[Example](../examples/hash_entry_cursor.mojo) · [Tests](../tests/test_hash_entry_cursor.mojo)

`table.entry_cursor()` borrows the map read-only. End the borrow
before any mutation, move or drop. A cursor copy shares the borrow
and advances independently. Use `remaining()` for the number of
unread entries. Construction, copying and this query take O(1).

`cursor.read(destination)` replaces the first
`min(len(destination), remaining())` initialized rows of a mutable
span of HashEntry and returns that count. Retain the output as
independent copies, with the key and value types' copying semantics.
Unused output slots are unchanged. Empty output and exhausted cursors
make no progress. The order matches `entries()` on the same unmodified
map. No order across different maps or layouts is promised.

Each read scans from the first unexamined slot. Decrement the exact
remaining count once per live slot, never for a deletion marker.
Each live pair is therefore copied once over the traversal. An
individual read costs O(1+slots examined), worst O(1+capacity),
plus copying and replacement costs. Zero-capacity reads take O(1).
Total work over p calls is O(p+capacity) plus element costs. Scratch
is O(1) beyond the supplied buffer and any per-element allocations.

Grouped tables reuse the high bits of the control bytes. A set
bit marks a live entry. Read a full control group at a time,
extract the least significant remaining bit first and retain the
remaining mask across page boundaries. The immutable borrow
covers both arrays, so the mask stays valid. Each control group
is read at most once. The initialized probe padding supports
a full load even when the table is shorter than one group. Every
real slot precedes its mirror and the count stops after the last
real entry. The scalar layout has no such arrays or mask.
