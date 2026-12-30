# BiMap

Run `pixi run example-bimap` to map names to numeric IDs. Both
`BiMap[String, Int]` and `BiMap[Int, Int]` use explicit direction names.
The map stores each pair once. An index on the left identifies the right
partner and an independent index on the right identifies the left partner.

## Inverse invariant

For every live (l,r), the left lookup at l and the right lookup at r name
the same row, and no other row is equivalent to l on the left or to r on
the right. Every link in either index resolves to a live row in the
correct bucket. Thus `left_for(right_for(l))` is equivalent to l and
`right_for(left_for(r))` is equivalent to r.

- `insert(l,r)` consumes both arguments and returns a `BiMapInsert`.
  Only `inserted` changes the relation. `same_pair` means both keys
  already identify one pair. `left_conflict` and `right_conflict` mean
  exactly the named key is already present. `cross_conflict` means both
  keys exist in different pairs.
- `right_for(l)` and `left_for(r)` borrow the partner read-only or raise
  on a missing key. `contains_left(l)` and `contains_right(r)` test
  membership. End all borrows before mutation, transfer or destruction.
- `replace_left(old,new)` renames a left key, retaining its partner.
  `replace_right(old,new)` renames a right key. Each consumes new, even
  if old is missing or new belongs to a different row. These failures
  return False unchanged. An equivalent replacement in the same row
  succeeds and stores the new representative.
- `remove_left(l)` and `remove_right(r)` destroy the entire pair when
  present and return False on a miss. `clear()` destroys all pairs and
  releases storage. Empty lookups, renames and removals are misses.
- `len` is constant time. Assuming stable well-distributed hashes and
  constant key costs, lookup takes expected O(1), updates expected
  amortized O(1), clear O(n+1), space O(n+1). All operations are serial.
  Preflight both indexes before a write. Any recoverable error leaves
  the stored pairs unchanged and drops transferred arguments.

## Keys and ownership

The full signature is
`BiMap[L, R, hash_left, hash_right, equal_left, equal_right]`. Supply thin
non-raising functions at compile time. Each hash takes the corresponding
key by borrow and returns UInt64. Each equality takes two keys on that
side and returns Bool. Defaults use the same hash as HashMap and ordinary
equality, requiring Hashable and Equatable respectively. With explicit
policies the only storage constraints are Movable and Deinitable.
Each equality must be a stable equivalence relation, and equal keys must
give the same hash. Moving or copying a key must preserve those properties.
Avoid interior mutation or external aliases that change stored keys.

A copy is available if both sides are copyable. It copies both directories
and each live pair, with the key types' own copy semantics. Copy and
destruction take O(n+1) time. Copy adds O(n+1) space. A move transfers
the buffers in O(1). Size overflow raises before any insertion write.
Actual allocation failure follows stdlib List. Element operations,
including destruction, must not reenter the map.

## Structure, correctness and cost

The design uses separate chaining (CLRS fourth edition, chapter 11) and
the geometric dynamic table argument in §16.4. As in [MultiIndex](multi-index.md)
a dense List owns the payloads and checked mutations update both views.
HashMap uses copyable keys and movable values with linear probing. Storing both directions
as ordinary maps would duplicate both keys and require copying them.
Here the same small chain implementation serves both sides, with only
integer heads and links outside the pair storage.

At capacity C each directory has C heads and C next links. Each head
starts a chain for one bucket. Next links are indexed by live row position,
with −1 ending a chain. A new row is unique on each side because insertion
searches the two chains before changing capacity or contents. The returned
hashes are reusable after growth by applying the new mask. Prepending
the row once to each chain establishes the inverse invariant. A rename
searches only the changing side. Once conflict checks pass, redirect the
old incoming edge and prepend to the new bucket if the bucket changes.
The partner and its index are unaffected.

Removal unlinks the row on both sides. If the last row moves into the
hole, change its unique incoming edge in each chain to the new position,
then transfer its outgoing link. Doing this after unlink handles adjacent
nodes, including the case where the last row pointed at the erased one.
The old last position is no longer reachable and its next link is
overwritten on reuse. A resize reconstructs each index by head insertion
from the dense rows, taking linear time even under total collisions.

Bucket counts are powers of two. At unit load grow from 0 to 8 or
double. At 1/4 occupancy halve down to a floor of 8. The next resize
takes Ω(C) updates after a resize to C beyond the small floor. This pays
for initialization, moves and reindexing. Storage including peak resize
space is O(n+1), with O(1) scratch otherwise. Add actual costs for each
key hash, equality, move and destruction. Rebuilding hashes every resident
key on each side once.

For chain lengths a and b, a left-only query takes O(1+a) and a right-only
query O(1+b). Rename visits at most a constant number of chains on one
side. Insert and removal visit both. With well-distributed low bits on
the relevant side the expected length is O(1+n/C). Bad hashes on one
side can make that side's operations linear without slowing the other
side's point lookup. A single update is worst-case O(n+1) even with
unit-cost keys. Inserting n distinct left keys with a constant left hash
takes Θ(n²) comparisons. Probes follow dependent links. There is no
dense SIMD metadata scan or parallel mutation.

## Validation

`pixi run test-bimap` checks both directions after each operation against
two independent stdlib Dict values and a separately updated flat List.
The 12,800 transitions use the [Boost.Bimap trace](references.md#boostbimap-two-unordered-sides)
with default, asymmetric and constant hashes. Additional tests cover
same-type string keys, distinct equivalence policies, changing a stored
representative, move-only destruction, compaction and copies. With
1,024 colliding left keys and dispersed right keys a left miss compares
1,024 keys and a right hit compares one. Construction hashes at most
2,048 times per side including reindexing. Build each
`tests/compile_fail/bimap_*.mojo` separately using
`pixi run mojo build -I src`. Writes through lookups and old references
across growth, rename or removal and reuse must fail to compile.

## Measurements

Use the [single-thread protocol](references.md#single-thread-measurements).
Insert signed 64-bit pairs (i, 2n−1−i) in increasing order for
0 ≤ i < n. Build measures those insertions into an empty relation,
including allocation and growth, excluding destruction. Each other batch
starts prebuilt. Run max(131072,n) operations. At step j, q = (40507j)
mod n and w = j div n. Query by q on the left or by 2n−1−q on the right.
Rename changes left key q + 2n(w mod 2) to q + 2n((w+1) mod 2).
Sum partner values or success flags, then sum all final keys outside the
timer. All checksums agreed.

Initial recomputes hashes when linking and always relinks on rename.
Kiln reuses the preflight hashes and skips relinking within the same
bucket. The two-Dict model checks both sides before inserting and updates
the inverse on rename. Boost uses two unordered unique views with the
default Boost integer hash and a counting allocator. For these sequential
keys the external hash and bucket layout can avoid collisions. Times are
median ns per operation (min–max), with Build divided by n.

| CPU | n | Operation | Initial | Kiln | Two Dicts | Boost |
|---|---:|---|---:|---:|---:|---:|
| Intel | 12 | Right for left | 13.7 (10.0–14.7) | 5.0 (4.7–7.1) | 5.3 (5.1–5.5) | 4.9 (4.9–5.5) |
| Intel | 12 | Left for right | 4.9 (4.9–5.2) | 5.0 (5.0–5.1) | 4.9 (4.8–4.9) | 5.0 (5.0–5.6) |
| Intel | 12 | Rename | 13.2 (12.4–13.9) | 11.4 (11.3–11.6) | 36.2 (35.9–37.1) | 12.5 (12.1–12.7) |
| Intel | 12 | Build | 35.1 (34.1–39.3) | 28.0 (26.4–35.1) | 17.4 (15.4–19.9) | 17.4 (16.8–18.7) |
| Intel | 12288 | Right for left | 10.9 (10.7–11.2) | 10.9 (10.5–11.2) | 5.9 (5.8–5.9) | 5.1 (5.1–5.2) |
| Intel | 12288 | Left for right | 24.0 (11.2–25.3) | 24.2 (23.8–25.0) | 12.2 (12.2–12.3) | 5.2 (5.1–5.2) |
| Intel | 12288 | Rename | 84.8 (84.6–85.0) | 82.8 (82.6–83.2) | 93.5 (92.6–95.2) | 16.9 (16.7–17.1) |
| Intel | 12288 | Build | 105.5 (102.7–112.4) | 81.6 (78.6–86.5) | 68.4 (66.6–69.1) | 29.5 (29.3–30.9) |
| Intel | 196608 | Right for left | 31.2 (31.1–33.3) | 31.3 (31.0–37.7) | 15.2 (14.9–15.8) | 9.1 (7.3–11.2) |
| Intel | 196608 | Left for right | 31.8 (31.4–34.2) | 31.8 (31.6–33.5) | 15.6 (15.0–16.6) | 10.3 (8.2–11.6) |
| Intel | 196608 | Rename | 90.3 (60.3–94.8) | 42.4 (42.3–43.3) | 110.3 (64.5–115.0) | 33.4 (33.2–36.6) |
| Intel | 196608 | Build | 122.2 (120.5–128.2) | 95.5 (94.2–99.6) | 78.9 (77.9–81.6) | 31.7 (31.2–32.6) |
| AMD | 12 | Right for left | 3.8 (3.8–5.5) | 3.8 (3.8–3.9) | 3.7 (3.7–3.7) | 1.4 (1.4–1.4) |
| AMD | 12 | Left for right | 4.1 (4.1–4.1) | 4.1 (4.1–4.1) | 3.5 (3.5–3.5) | 1.5 (1.5–1.5) |
| AMD | 12 | Rename | 10.0 (10.0–10.0) | 9.0 (9.0–9.0) | 32.8 (32.7–32.9) | 5.0 (5.0–5.2) |
| AMD | 12 | Build | 35.1 (32.6–36.8) | 28.4 (24.3–29.3) | 16.7 (15.0–25.0) | 8.3 (7.5–8.3) |
| AMD | 12288 | Right for left | 7.9 (7.8–7.9) | 7.1 (7.1–7.2) | 4.2 (4.2–4.2) | 1.7 (1.6–1.7) |
| AMD | 12288 | Left for right | 7.7 (7.6–7.8) | 7.5 (7.3–7.5) | 4.1 (4.1–4.1) | 1.6 (1.6–1.7) |
| AMD | 12288 | Rename | 30.3 (30.1–30.4) | 29.5 (29.3–29.7) | 33.2 (33.0–33.4) | 6.5 (6.4–6.5) |
| AMD | 12288 | Build | 39.7 (39.1–41.6) | 29.5 (28.3–31.5) | 22.0 (21.5–24.2) | 14.1 (14.0–14.7) |
| AMD | 196608 | Right for left | 14.4 (14.4–14.4) | 14.3 (14.2–14.3) | 6.4 (6.3–6.5) | 2.2 (2.2–2.3) |
| AMD | 196608 | Left for right | 14.5 (14.5–14.5) | 14.5 (14.4–14.5) | 6.2 (6.1–6.3) | 2.2 (2.2–2.3) |
| AMD | 196608 | Rename | 37.1 (37.0–37.1) | 36.1 (36.0–36.2) | 69.9 (67.7–77.7) | 10.1 (9.8–10.2) |
| AMD | 196608 | Build | 57.2 (57.0–57.8) | 40.8 (40.5–41.1) | 27.8 (27.7–27.9) | 14.5 (14.2–16.1) |

Resident bytes per live pair after construction include the owner and
requested storage, excluding allocator overhead and transient growth.
Native storage counts pair capacity and both sets of heads and links.
For each Dict count its owner, SwissTable capacity × (entry size + one
control byte), 16 extra control bytes and the Int32 order array capacity.
For Boost count the owner plus live bytes requested via the allocator.
Both hosts gave the same sizes.

| n | Both native versions | Two Dicts | Boost |
|---:|---:|---:|---:|
| 12 | 74.0 | 89.3 | 138.0 |
| 12288 | 64.01 | 76.01 | 64.02 |
| 196608 | 64.00 | 76.00 | 64.00 |

Build and rename medians fell at every size on both hosts. Reusing the
hash removes one hash evaluation per inserted key outside resizes.
The two point queries perform the same chain walks as before. Variation
in the Intel series, especially at 12 pairs, and uncontrolled frequency
make point timing differences unsuitable for a speed claim.

## F401 · Extract a stored relation

`map.extract_left(key)` and `map.extract_right(key)` borrow
the probe and return an optional owned pair, always in (left,
right) order. A miss, including in an empty map, returns None
without change. On success both indices lose that relation.
The result holds the actual stored representatives, including
move-only fields. An equivalent probe never replaces either
field. End all map borrows before mutation. The result is
independent of later edits, moves or destruction of the map.

Use the same unlink and last-row repair as removal. Exchange
the displaced final row with the removed one so no field must
be copied. Expected amortized O(1), worst-case O(n+1) including
collisions and a possible resize, O(1) scratch except for O(n+1)
during resizing, assuming constant key and move costs.

## F402 · Replace a whole relation

`map.replace_pair(old_left, new_left, new_right)` borrows the
old probe and consumes both candidates, even on failure. Return
False for absence, an empty owner or either candidate matching
another row. Both views then keep their original representatives.
True installs both new representatives, even for equivalent keys.
End borrows first. The operation performs both conflict checks
before changing either chain. Relink only the sides that change
buckets and replace the dense row once. Expected O(1), worst O(n+1)
time under the same key assumptions, O(1) auxiliary space.

## F403 · Swap partners

`map.swap_partners(a, b)` borrows two left probes. If either is
absent return False unchanged, including on an empty map. Two
probes finding one row succeed without edits. Otherwise return
True and exchange the actual right owners, keeping both left
representatives and every other association. End map borrows
first. Expected O(1), worst O(n+1) including collisions. Use
O(1) scratch with no table allocation. Hold one row outside
the dense List temporarily to obtain two distinct mutable
fields. A pop leaves room for its matching append. No chain
walk or callback observes intermediate rows. Relink only the
right indices and only if the buckets differ.

## F404 · Merge disjoint relations

`destination.merge(source)` requires distinct mutable owners of
the same BiMap type, with the same stable hash and equality policies.
End borrows from both maps. Return the number of transfers, zero
for empty source. Move each source pair whose two representatives
are free in the destination, keeping every conflict in the source.
The order of visits is unspecified. No copies, replacements or
destruction of keys. A capacity error leaves earlier transfers in
place and retains the current pair in the source.

Walk dense positions backward. After a successful removal only
an already examined final row can fill that hole. It was kept
due to a conflict, which cannot disappear as the destination grows.
Unexamined positions stay fixed even if the table shrinks. For
initial sizes d and s this costs expected amortized O(s+1), worst
O(1+s(d+s+1)) with collisions and geometric rebuilds. Auxiliary
space is O(1) except for O(d+s+1) temporary table space on resize.
