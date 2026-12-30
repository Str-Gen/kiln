# Reusable blocks and shared values

Use [`ChunkPool`](../examples/chunk_pool.mojo) when the size is a
small multiple of a fixed byte count. Use
[`ObjectPool`](../examples/object_pool.mojo) when each key owns one
value. Use a [`FlyweightFactory`](../examples/flyweight.mojo) when
equal values should share storage and callers need read-only access.

## Contiguous bytes

`ChunkPool[bytes_per_slot, block_slots]()` starts empty. A block has
1 to 64 slots, default 64. The slot byte count and total block size
must be positive and fit in `Int`. `acquire(count=1)` finds adjacent
slots within a single block and returns a `PoolKey`. `view(key)`
borrows a flat span of `count * bytes_per_slot` bytes. Each successful
acquisition zeros every byte, including when reusing an old slot.
`release(key)` frees the entire run. It does not erase the bytes.

`len(pool)` counts occupied slots, `allocations()` counts runs,
`block_count()` counts resident blocks and `capacity()` counts their
slots. A request can cause growth even when total free space would
suffice. Fragmentation and block boundaries both matter.

## Owned objects

`ObjectPool[T, block_slots]()` supports movable values including
move-only records. `insert(value^)` consumes one value. Borrow it
through `pool[key]`, transfer it back with `remove(key)` or drop it
with `destroy(key)`. Destroying the pool drops all remaining
objects. Growth may relocate descriptors but leaves live payload
storage in place. The compiler still requires a borrow to end before
structural mutation. `len(pool)` counts live objects.

For both pools a copied key identifies the same allocation. Keys
survive moving their owner. `key.slots()` retains the initial length
after release. `contains(key)` checks current liveness in this pool.
Use keys as returned. A stale key retains the identity alone.
`release_empty()` frees wholly unused blocks and returns their
number. Partial blocks retain every live key.

`PoolError.invalid_count` reports a request outside the block limits.
`stale_or_foreign` covers an invalid key, including a released key
whose space has since been reused. `exhausted` covers representability
limits on growth or allocation tickets. Tickets never wrap. The
storage allocator follows the standard library's failure behavior.

Every acquisition takes amortized constant time for fixed block and
slot sizes, plus payload costs and zeroing the selected bytes. Blocks
are listed by their longest free run, and a 64-bit mask marks the
nonempty lists, so a run of any length finds the tightest fitting
block without a scan. All queries and individual releases take
constant time apart from object costs. Reclamation scans the peak
block descriptor count and drops the released storage.

## Canonical values

`FlyweightFactory[T]()` consumes values with `intern(value^)` and
returns copyable `Flyweight[T]` handles. `handle.value()` borrows the
value immutably. A handle keeps its entry alive independently of
the factory. Equality compares shared identity in O(1). Separate
factories always produce distinct identities.

Equal keys need equal hashes. Keep both stable, including through
aliases. A custom third type parameter accepts a hash function.
Full equality resolves collisions. A duplicate drops the submitted
value. The default retains one strong reference per entry until the
factory is destroyed. `len(factory)` and `entry_count()` both count
stored entries in O(1).

[`FlyweightFactory[T, True]`](../examples/tracked_flyweight.mojo)
holds weak references. Dropping the last handle immediately drops
the value. The next equal key can create a new identity. Here
`len(factory)` scans for live entries. `entry_count()` includes
expired entries in O(1). `collect()` returns the number swept and
uses expected linear time and temporary space in the index size.
Inserting also cleans expired neighbors and periodically sweeps
the whole index. Explicit collection in the default mode returns 0.

Interning takes expected amortized constant time with a good hash
and bounded key costs. A collision chain can require linear time.
Factories are single-threaded. Hashes, equality and destructors
must not reenter the factory.

[Design and measurements](f-series/review-wave29.md) ·
[Boost.Pool and Boost.Flyweight](references.md#boostpool-and-boostflyweight)
