# B11 · string pool

StringPool owns immutable canonical String copies until destruction.
intern borrows its input and returns a StringID, including for empty
or embedded NUL. Equality is byte equality within one pool, with no
normalization. resolve returns a read-only borrow and raises for a
foreign ID. End borrows before modifying, moving or dropping the pool.
IDs survive owner moves. No global pool or implicit reclamation.

The dense BiMap has no erasures here. Position is therefore
insertion rank, unchanged on reallocation. IDs retain one ArcPointer
identity token, preventing reuse across live IDs without retaining
strings. ID equality, copy, move, pool construction, len, move and
resolution cost O(1). Uniform stable hash lookup takes expected O(1+m)
for m input bytes, O((n+1)(m+1)) with collisions. Insertion checks
capacity before publication. A geometric rebuild also hashes resident
bytes, O(n+B) for B total bytes. Retained space O(n+B+1) plus external
IDs. Dependent bucket walks stay scalar. Tests use collections/dict.mojo
with canonical IDs and forced collisions.

[Boost replay and timings](references.md#b11)
