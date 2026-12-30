# Scalar HashMap and HashSet

See [batch operations](hash-batches.md) for ordered duplicate handling,
merging and reading entries into caller-supplied storage.

Native CPU-only Mojo, based on CLRS,
*Introduction to Algorithms*, **fourth edition, Chapter 11**, especially §11.4
(open addressing, linear probing, and deletion markers). This is an original
implementation of those algorithms using Mojo ownership primitives. See
[optional SIMD probing](hash-probing.md) for the separate control layout
and the additional setdefault operation. Concurrent access, stable
addresses and stable iteration order remain outside the contract.
No performance or layout equivalence to another implementation is claimed.

The original scalar implementation started from main commit `07e302c` and
used Mojo 1.1.0 (`8189361e`).

## Types and laws

```mojo
from datastructures import HashMap, HashSet, HashEntry

# Optional third map parameter / second set parameter:
def collide(key: Int) -> UInt64:
    return 7

# HashMap[Int, String, collide]() and HashSet[Int, collide]() are valid.
```

- `HashMap[K,V,hash_key]`: K is `Copyable & Deinitable & Hashable & Equatable`;
  V is `Movable & Deinitable`. `HashSet[K,hash_key]` uses the same K constraint.
  Copying a map or entry, `get`, `entries`, `entry_cursor` and the
  copying range insertions require `Copyable` values. Key snapshots,
  borrowing, insertion, replacement, merge, retention and deletion
  support move-only values. Rehash moves entries into independently
  initialized empty slots. [Unique owners](pointer-hash.md) use this
  path without transferring payloads.
- `hash_key` is a compile-time `def(K) thin -> UInt64` function. The default
  invokes stdlib `hash(key)`. An override replaces that hash completely; K still
  has the same trait constraints. It enables exact constant-hash and identity-
  hash tests without changing production table logic or relying on random seeds.
- Equality is a stable equivalence relation (reflexive, symmetric, transitive).
  Equal keys **must have equal hash results**. Hash and equality are pure,
  deterministic during table use, non-raising, and independent of mutable global
  or aliased state. No table operation may mutate a retained key's identity.
  Raw floating-point NaNs do not meet reflexive equality. Violating these laws
  can cause missing lookups or logically duplicate keys; traits cannot prove them.
- Element copies must have independent value semantics to obtain independent
  containers and snapshots. Shared references inside a user-defined copy retain
  whatever sharing that type defines; the table cannot deep-copy arbitrary
  pointees. Tests use owning String/List payloads and custom copyable records.
- Costs below assume constant-size elements and constant-cost hash, equality,
  move, copy, and destruction. Add actual payload bytes and operation costs for
  strings, lists, or other variable-size values. There is no requirement for a
  default-constructible key or value.

## Public contract

Let n be live entries, d tombstones, and C physical slots. A fresh container
has C=0; otherwise C is a power of two at least eight. `HashEntry[K,V]` is a
movable owned record with writable `key` and `value` fields. Its copyability
follows the value type. Consuming `entry^.into_value()` drops the key and
returns the owned value in O(1) plus user move and destruction costs.

| Operation | Ownership, behavior, empty cases | Time under constant-cost elements |
|---|---|---|
| `HashMap[...]()` / `HashSet[...]()` | Lazy empty; no slot array yet | O(1) |
| `len(container)` | Live count, zero if empty | O(1) |
| `capacity()` / `tombstones()` | Physical slot / deleted slot count | O(1) |
| `map.insert(key,value)` | Consumes arguments; True for new key, False for replacement | Expected amortized O(1); see rehash bound below |
| `set.insert(key)` | Consumes key; True for new, False for duplicate | Same as map insertion |
| `get(key)` | Borrows query; map returns `Optional[V]` value copy; set returns `Optional[K]` retained-key copy; None if missing/empty | Expected O(1), worst O(n+d+1), plus copying |
| `map.borrow_value(key)` | Borrow stored mapped value, preserving receiver mutability; raise `Error` if missing/empty | Expected O(1), worst O(n+d+1) |
| `contains(key)` / `key in container` | Borrow query; no mutation; missing/empty False | Expected O(1), worst O(n+d+1) |
| Map `extract_entry(key)` | Borrow query and return the original owned pair on a hit, None on a miss or empty input. Preserve capacity and mark a deletion. End all borrows first. | Expected O(1), worst O(n+d+1), plus moves |
| `remove(key)` | Borrow query; destroy entry if present; True iff removed, missing/empty False | Expected O(1), worst O(n+d+1), plus destruction |
| `search(key)`, `delete(key)` | Textbook names: map `search` is `get`, set `search` is `contains`, `delete` is `remove` | As those operations |
| [`map.retain(keep)`](blue1/hash_retain.md) | Remove rejected entries and compact even if all pass | Expected O(C+1), worst O(C+k²+1) for k survivors |
| `clear()` | Destroy every entry, clear tombstones, retain C; empty allowed | O(C+1) |
| `reserve(count)` | Ensure capacity for count **total** live entries; never shrink | O(1) if satisfied, otherwise rehash bound |
| `copy()` | Compiler-generated independent owning copy; retains capacity and tombstone layout | O(C+1), plus payload copying |
| `map.entries()` | Owned `List[HashEntry[K,V]]`, unspecified order, empty list if empty | O(C+n+1), plus payload copying |
| `keys()` | Owned `List[K]` on either container, unspecified order | O(C+n+1), plus key copying |
| Move `container^` | Consume source and transfer ownership | O(1) |
| Destruction | Destroy remaining live payloads and owning slot array | O(C+1), plus destruction costs |

Insertion of an equal key **retains the original key object**. The map destroys
its old value and the incoming duplicate key, then owns the incoming value.
The set destroys the incoming duplicate key and retains the original key.
Both return False; neither rebuilds or changes size on a duplicate. This allows
equality based on an ID while retaining the first key's descriptive payload.
Call `.copy()` on an input when the caller needs to retain it; using `^` transfers
ownership. `get` and snapshot operations return owned copies. Map missingness
remains distinguishable from a present Optional-valued element.

Reserve rejects negative counts and requests whose power-of-two slot count or
slot byte size cannot fit signed Int, before mutating the table. Zero on a lazy
empty container is a no-op. A satisfied reserve leaves tombstones in place.
Reserving count ensures that many live entries fit without capacity growth;
intervening deletions can still trigger same-capacity cleanup. Insert performs
capacity checks before table mutation; owned input arguments are nevertheless
consumed on a raised capacity error. Allocation failure follows stdlib List,
not a recoverable allocation guarantee introduced by this API. Element/hash
operations are non-raising.

`borrow_value` ties the result to the map slot's value. End the borrow before
mutating, moving, or destroying the map. Rehash can move every retained object.
Snapshots and copies survive any subsequent source update, removal, clear,
reserve, move, or destruction. Snapshot order may change after any mutation; no stable
addresses or ordering are promised. Do not access a container concurrently with
mutation; no synchronization or concurrent API is supplied.

## Storage, probing, deletion, and proofs

Each slot owns `Optional[HashEntry[K,V]]` and a `used` Boolean:

| State | used | Optional |
|---|---|---|
| Never occupied (empty) | False | None |
| Live | True | Some(entry) |
| Deleted (tombstone) | True | None |

`HashSet` wraps `HashMap[K,Bool,hash_key]` with a dummy True value, so insertion,
removal, allocation, rehash, cleanup, and copy use the same table implementation.
Storage is O(C) slots plus owned payload storage; d <= C contributes metadata,
not live payloads. Snapshots add O(n) result slots plus copied payloads. Rehash
holds old and new arrays simultaneously: O(Cold+Cnew) slots at peak. Copy has
O(C) additional slots. Reserve may make C arbitrarily larger than live n.

For hash h, probe slots `(h + i) mod C`, i=0,1,..., using low-bit masking since
C is a power of two. The implementation increments and masks a bounded index,
so it does not rely on overflowing signed addition of h+i. Search records the
first tombstone, continues past it to check for an equal key, and stops only on
an equal live key or a never-used slot. On absence, insertion uses the first
recorded tombstone, or that empty slot. It must not stop at the first tombstone:
a duplicate may be later in the chain.

**Termination.** Every probe visits at most C slots, an explicit for-loop bound.
Incrementing by one modulo C visits every index exactly once before repetition.
The maintained occupied load `(n+d)/C <= 3/4` guarantees an empty slot for C>0,
so valid-table searches terminate earlier. C=0 returns absence immediately.
Rehash's insertion loop terminates because destination capacity is at least
twice the number of entries to move; some destination slot is always empty.

**Probe-chain preservation.** Initially there are no live entries. Insertion
places a new key before the first empty on its probe sequence, preserving the
property that every preceding slot is used. Search tests all live slots along
that prefix. Deletion sets only the Optional to None, leaving used=True, so no
empty is introduced into another key's prefix. Tombstone reuse also retains
used=True. Equal-key update does not move the key. Rehash reinserts every live
key into an empty array with the same insertion rule; clear has no survivors.
Thus a retained key remains reachable, and no equal duplicate is inserted.

**Ownership during rehash.** Allocate and initialize all new empty slots before
moving anything. For each old Some, `Optional.take()` transfers exactly one
entry and leaves None; then move that entry into exactly one new empty Optional.
No key/value copy occurs. The remaining old array contains only empty Optionals,
so its destruction cannot destroy a moved payload. New live Optionals own those
payloads and destroy them exactly once on removal, replacement, clear, or final
destruction. All moves are compiler-checked. The scalar path uses no unsafe
pointer, manual initialization or manual destructor call. Removing a live
entry takes its optional, leaving None and destroying both fields. Replacing only its value destroys only the old
value; the unused owned incoming key is automatically destroyed. Copy uses
List/Optional/entry element copies, leaving the source intact. Lifecycle tests
count constructed/copied/destroyed objects and verify balance after scope exit.

## Loads and complexity

Live load is n/C; occupied load is (n+d)/C. Both are defined as zero at C=0.
They are deliberately different:

1. A new insertion that would put n above C/2 grows to the smallest power of two
   at least max(8, 2(n+1)). Existing-key replacement never grows.
2. Otherwise, if occupied+1 would exceed 3C/4, rebuild at the same capacity,
   discarding tombstones. This conservative test also applies when insertion
   could have reused a tombstone.
3. Rehash sets d=0. Removal decrements n without changing occupied count;
   clear sets n=d=0 and leaves C unchanged. No automatic shrinking occurs.

Under sufficiently well-distributed hashing (e.g. independent uniform home
slots for distinct keys and a nonadversarial workload that does not select keys
or deletions to engineer clusters), bounded occupied load gives expected O(1)
probe lengths for linear probing. Mere equality-compatible hashing does **not**
guarantee this: weak low bits and constant hashes form long primary clusters.
No denial-of-service resistance is promised. CLRS uniform-probing bounds should
not be transplanted as exact constants for this linear probing policy.

A search/removal/non-rehashing insertion can inspect O(n+d+1) slots, bounded by
O(C+1). Without tombstones this is O(n+1), the familiar **O(n) worst case** with
constant hashes. After mass deletion, d may greatly exceed n, so claiming an
O(n_live) worst case regardless of tombstones would be false. Even an empty
previously used table may scan a tombstone cluster. Explicit reserve also makes
capacity-based operations more expensive than n-based notation would suggest.

Rehash scans Cold slots, initializes Cnew slots, and reinserts n keys. Expected
cost is O(Cold+Cnew+n); adversarial collisions can require 1+2+...+n probes,
so its worst case is O(Cold+Cnew+n²). Consequently a single insertion that
rebuilds is expected O(C) and can be quadratic with constant hashes, even though
its ordinary probe phase is only linear. Reserve has the same bound when it
actually rebuilds; it is an explicitly charged bulk operation.

Expected **amortized** insertion is O(1), including automatic rebuilds. Growth
is geometric. After a rebuild, occupied=n<=C/2; reaching the occupied threshold
again requires at least C/4 new empty-to-used transitions, each caused by a new
insertion. A same-capacity O(C) expected cleanup is therefore charged across
Omega(C) intervening insertions. Growth similarly requires Theta(C) additions
between geometric capacities. Removes create no new used slots; duplicate
updates and tombstone reuse do not increase occupied load. Explicit reserve,
clear, copying, and snapshots are charged at their own stated costs. This is
an algorithmic bound, not a conclusion from elapsed-time plots.

## Stdlib overlap and external target

The installed distribution contains `lib/mojo/std.mojoc`. Its APIs were compiled
with Mojo 1.1.0; implementation inspection used matching Modular tag
`mojo/v1.1.0`, commit `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`.
Pinned source URLs, licenses, and the Boost dependency pin are in
[references](references.md#scalar-hash-containers).

Inspected `Dict`, `Set`, `_swisstable`, `Optional`, `Hashable`, `Equatable`, and
List owning storage. Dict has SIMD groups of 16 control bytes, hash fingerprints,
and insertion-order tracking; Set wraps Dict. They support broader APIs and
conditionally copyable/movable elements. This library intentionally duplicates
basic associative functionality with a scalar linear-probing contract,
copyable elements, explicit owned snapshots, lower load limits, no order
tracking, and original-key retention. No capability gap or speed advantage is
required to justify the selected scalar baseline. Default hash internals and
compiler code generation may use machine-vector instructions; the **table's
probing algorithm** is scalar, not a claim that every generated instruction is.

Boost.Unordered `unordered_flat_map` / `unordered_flat_set` are the sole external
semantic targets. Use map `insert_or_assign` to match replacement and original-
key retention, and set `insert` to match duplicate rejection. Boost uses groups
of 15 slots, metadata with reduced hashes/overflow information, quadratic group
probing, and platform-dependent SIMD or word operations. Its erasure metadata,
load policy, references/iterators, allocator choices, and copy capacities differ.
Mojo returns Optional copies where Boost returns iterators/end. Compare Boolean
results, sizes, and logical key/value contents, **never iteration order**, memory
layout, capacities, or timings. No foreign code is a library/runtime dependency.

## Validation history

The hash-container test file and its Pixi task were removed at the user's
request during integration into main. The results below describe the original
validated implementation at commit `0d675ee`; the six test groups remain
available in that commit, but are not part of the current default test suite.

```sh
pixi install --locked
pixi run fmt
pixi run test
pixi run build
pixi run example-hash-containers
```

The original six groups in `tests/test_hash_containers.mojo` covered:

- 22,500 operations against an independent unsorted linear entry-list model:
  three hash functions (stdlib, identity, constant), three fixed seeds
  (1, 20260930, 987654321), 2,500 steps each. Includes replacement, membership,
  removal, reserve, independent copy mutation, and clear; checks every result,
  all snapshot contents, and internal reachability/load/count invariants.
- Empty/missing cases, zero/negative/oversized reserve, no mutation on invalid
  reserve, signed Int extrema, and present-but-empty Optional values.
- 512-key constant-hash clusters, four delete/reinsert cycles, growth, reserve,
  duplicate detection behind a tombstone, and explicit wraparound slots 7,0,1,2.
- Occupied-load saturation at 24/32 deleted slots; bounded absence, copy of a
  tombstone-only table, same-capacity cleanup, and clear retaining capacity.
- Custom equality-by-ID owned keys, retained-key payloads, nested List[String]
  values, snapshots/copies surviving source mutations, moves into a nonempty
  destination, String/String and String set specializations.
- Instrumented owned key/value construction, copying, and destruction through
  growth, cleanup with survivors, replacement, removal, copy, snapshot, clear,
  and scope exit. Shared counters are test instrumentation only; payloads own
  independent Strings. Both rebuild paths copy zero payloads.

All exercised generic specializations were compiled by the original native test runner.
The full test suite and build require none of `sources/`, `experiments/`, or
`profiling/`. Boost trace producers and their raw results stay in those ignored
areas. See the [reference protocol](references.md#scalar-hash-containers) for
reconstruction. The 12,000-operation external comparison matched 665,680 output
lines exactly; this is semantic validation, not a performance measurement.

Validation on 2026-09-30: formatting, the full repository `pixi run test`, package
build, and the affected example passed. All six hash-container groups also
passed with `-O0`; the optimized/default runner passed as part of the full suite.
