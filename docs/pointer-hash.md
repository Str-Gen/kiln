# Hash-indexed owners

## F325 · Fixed payload addresses

`PointerHashMap[K,T]` stores each key with one non-null
`OwnedPointer[T]` in the [linear-probing map](hash-probing.md).
`T` need only be deinitializable. It can be constructed in place
without a move constructor. The map is move-only. Move a compatible
`HashMap[K,OwnedPointer[T]]` into it, or create it empty. Neither
operation iterates or allocates. The probe width and hash policy are
compile-time parameters. Width 1 is scalar. Widths 8, 16, 32 and 64
use grouped tags on little-endian CPUs. Every candidate still requires
key equality. Equal keys must have equal stable hashes.

`len(m)` and `capacity()` report the live and physical slot counts
in constant time. `key in m` and `m[key]` borrow the key for lookup.
A miss yields false or raises `PointerContainerError.missing_key`,
including on empty input. Indexing borrows the payload with the map's
mutability. End all borrows before moving, editing or dropping the map.
An unchanged numerical address conveys no additional access rights.
`keys()` copies the keys in unspecified order. It costs O(1 + C) time
and O(n) result space given capacity C and n entries. `clear()` destroys
the entries, retains capacity and resets all tombstones in O(1 + C).
Dropping destroys all remaining owners once.

As for open addressing in CLRS, 3rd edition, §11.4, expected probe
cost assumes well-distributed hashing. The table keeps at most half
its slots live and three quarters occupied. Lookups cost expected
O(1), worst O(1 + n + d) with d tombstones. `reserve(n)` provides room
for n total live entries, takes constant time when already sufficient
and rejects negative or unrepresentable counts before changing state.
Growth with capacity C′ costs expected O(1 + C + C′), worst
O(1 + C + C′ + n²) for collisions. Storage is O(1 + C) plus payloads,
with a second array during growth. Costs exclude user operations.
See [comparison notes](references.md#unordered-pointer-owners).

## F326 · Checked insertion and exchange

`insert(key^, owner^)` consumes both arguments. On success it returns
None. A duplicate returns the incoming owner untouched and leaves the
original key, address and value intact. A capacity error consumes the
arguments and leaves the map intact. To keep the owner on every
failure, pass a mutable `Optional[OwnedPointer[T]]` to
`try_insert(key^, pending)`. The key is consumed. The optional empties
only on success, signalled by true. An empty optional or duplicate
returns false. Hashing, lookup and any required growth happen before
the transfer.

`replace(key, owner^)` keeps the resident key and returns the previous
owner. A miss raises `PointerContainerError.missing_key` and consumes
the incoming owner. Replacement has lookup bounds. Both insertions
take expected amortized O(1), with the probe or growth bounds above
for one call and constant additional space outside rehash. A duplicate
does not trigger growth. No stored payload is relocated.

## F327 · Extraction

`extract(key)` borrows the lookup key and returns the owner on a hit.
`extract_entry(key)` also preserves the original stored key, even
when the lookup key is a different equivalent representative. Both
return None for a missing key, including on an empty table. The
result owns the allocation independently of the table. Dropping
it releases that allocation unless ownership was moved onward.

Both paths use `HashMap.extract_entry`. A successful probe takes the
entry and leaves a tombstone so all later collisions remain reachable.
Neither operation shrinks or rehashes. Each costs one lookup and O(1)
scratch, plus element costs. End earlier borrows before extraction.

## F328 · Transfer and merge

`dest.transfer(source, key)` moves the matching key and owner between
distinct maps. It returns false for a missing source key or a conflict,
leaving both maps unchanged. The source probe identifies the exact
slot. The destination searches using the stored representative and
its own hash policy. Only after a vacancy is available does the source
release that slot to the destination. A capacity error precedes the
transfer. The expected amortized cost is O(1), with the source probe
cost plus destination insertion bounds for a single call.

`dest.merge(source)` moves all nonconflicting entries in unspecified
order and returns the number moved. It checks representability for
the all-distinct case before changing either map. An empty source costs
O(1). Otherwise add a scan of its full capacity to the cost of inserting
each live source key. See [batch bounds](hash-batches.md). Both
operations retain source capacity and tombstones, keep both original
entries on conflict and use O(1) scratch except for destination rehash.
End borrows from both maps first. Hash and probe policies may differ.
No key or payload copy is required. Each owner stays unique.

## F377 · Index an owner by a projected key

A `PointerKey` policy declares an `Element` that need only be
deinitializable, a copyable, equatable and hashable `Key`, and
a static `key(value)` producing an owned key from a borrow.
`PointerHashSet[Policy, hash_key, probe_width]` uses the hash and
width defaults of [PointerHashMap](#f325--fixed-payload-addresses).
The move-only set starts empty, without allocation. Each slot
pairs a key with exactly one fixed-address owner whose projection
equals that key. Require stable, deterministic projection, equality
and hash, including in the presence of interior mutability.

`add(owner^)` takes an OwnedPointer, projects once, and returns
true on insertion. On duplicate it destroys the incoming owner,
keeps the original and returns false. A capacity error consumes
the argument and leaves the set unchanged. Use expected amortized
O(1) work plus projection and destruction costs. A rebuilding
insertion can cost O(1+C+n²) for capacity C and n entries. The
backing map handles the same load, growth and collision bounds
as F325. Count independent key storage in addition to the payloads.

`key in s` checks membership and `s[key]` borrows the resident
object **read-only**, even on a mutable set. Missing keys, including
on empty input, yield false or raise `PointerContainerError.missing_key`.
No lookup projects another object. End borrows before mutation,
move or drop. The set delegates `len`, `capacity`, `reserve`, `keys`
and `clear` to F325 with the same bounds and empty behavior.
Growth and moves retain payload addresses. Clearing or dropping
releases each remaining payload once.

## F378 · Keep rejected owners

Choose `s.insert(owner^)` to return an optional containing the
unchanged incoming owner on duplicate, empty on success. A capacity
error consumes the argument. For recovery on either kind of
failure use `s.try_insert(pending)` with a mutable optional owner.
It returns false for empty input without projecting and false for
a duplicate. Both failures and capacity errors leave the optional
and set unchanged. True means insertion consumed the pending owner.

Both forms project a present owner exactly once, retain the first
representative of each key and follow F377 costs, address stability
and borrowing rules. The underlying map prepares a slot and finishes
any growth before taking an owner from the optional. There is no
fallible step between taking the owner and filling the slot.

## F379 · Recover an object and its stored key

`s.extract(key)` returns the removed OwnedPointer and
`s.extract_entry(key)` returns a HashEntry with the actual cached
key and owner. Both return None on a miss, including empty input.
An equal lookup key may have a different representation. Neither
operation projects again. End borrows before extracting. A returned
object is independent of the set and may be edited and reinserted
under a different key. The cached key in an extracted entry records
the projection before removal and does not track later edits.

One probe finds the resident slot, which becomes a tombstone
without changing capacity. This preserves the search path for
later collisions and the addresses of all objects. Expected O(1)
work, worst O(1+C), and O(1) scratch with the F325 assumptions.

## F380 · Transfer between owner sets

`dest.transfer(source, key)` looks up the **source** key. Both
sets must be distinct and have the same object type. Hash, probe
width and even projection or key type may differ. If the projection
policies match, retain the cached representative. Otherwise project
the resident object once under the destination policy. Return
false on a source miss or destination conflict, leaving both sets
unchanged. Return true after moving the owner. The destination
must have a prepared vacancy before releasing the source slot.
A capacity error leaves both unchanged. Add one source lookup
to F377 insertion costs and count any new projection separately.

`dest.merge(source)` requires the same projection policy. It
moves every nonconflicting owner and returns the count, including
zero on empty input. One common projection ensures two source
keys cannot compete for the same destination slot. For changed
projections choose a transfer order explicitly. The merge uses
[F328](#f328--transfer-and-merge) bounds and checks the all-distinct
capacity bound first. Neither form copies an object, moves it in
memory, changes source capacity or drops either conflict owner.
End all borrows on both sets before starting.
