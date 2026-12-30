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
