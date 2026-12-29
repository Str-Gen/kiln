# Property maps

A `ReadablePropertyMap` associates `Key` and `Value` types. A read
borrows the key and returns an owned optional. Absence does not change
the map. Invalid keys can raise. A `WritablePropertyMap` also accepts
`put(key, value)`, consuming the value even if the operation fails.
Bounds below exclude the cost of copying or dropping individual values.

## F221 · Edge identities

[Example](../examples/edge_property.mojo) · [Tests](../tests/test_edge_property.mojo)

`EdgePropertyMap[T](ids, values^)` takes the property list and
borrows an equally long list of original arc IDs in storage order.
These IDs must form a permutation of 0 through E−1. Empty is valid.
Construction fills an inverse array with −1 and assigns each slot
once, rejecting bad lengths, out-of-range IDs and repeats. E distinct
in-range assignments cover the domain, so every ID names exactly one
slot. Construction and copying take O(E+1) time and space.

`len`, `slot`, `get`, `put` and `at` cost O(1). Every ID operation
checks the domain before indexing. A failed write leaves storage intact.
Valid reads always have a value. `at` lends one element and `values()`
lends the complete span in **storage order**, both in O(1) with the
owner's mutability. End outstanding borrows before moving, replacing
or dropping the owner. Use IDs from the same numbering scheme, such
as the original positions returned by a filtered CSR view. Parallel
arcs and loops keep separate values. Materializing a filtered graph
can renumber its edges.

## F222 · Application keys

[Example](../examples/keyed_property.mojo) · [Tests](../tests/test_keyed_property.mojo)

`keyed_properties(table)` borrows a pinned stdlib `Dict`, including
an empty one, without duplicating its index. O(1) construction, view
copies and `len`. Copies alias the same table. Finish using the view
before moving or dropping that owner. A mutable origin enables
`WritablePropertyMap` and `put`. Immutable input permits only reads.
Each assignment copies the key and transfers the value. `get` uses
`Dict.find`, so a miss leaves the dictionary alone. Even an optional
value containing None counts as present.

The adapter holds a pointer to the dictionary itself. Every access
looks up the key anew, so growth through any view preserves the
others. Respect the dictionary's own borrow and invalidation rules.
Require stable hashes consistent with equality. With well-distributed
hashes, constant-cost element operations and capacity C, a lookup
takes expected O(1) and worst O(C+1), an update expected amortized
O(1). A resize takes O(C+1) extra space and can require O((C+1)²)
work with adversarial collisions.

## F223 · Transformed reads

[Example](../examples/transform_property.mojo) · [Tests](../tests/test_transform_property.mojo)

`transform_properties(map, operation^)` borrows any readable map and
takes a `PropertyTransform`. Its `Input` must match the source value
type and `apply` returns an owned `Output`. Construction takes O(1)
plus moving the policy and makes no reads. The result is readable
even when the policy is move-only. Copying is available for copyable
policies and copies the policy, retaining the same source. Keep that
source alive and in place until the last view use.

`get` performs one source read. Propagate its error or absence
unchanged, including a miss on an empty dictionary. For a present
value call `apply` exactly once and propagate its result or error.
There is no cache. Each layer needs space for a single intermediate
value and adds one call on hits. Dense and sparse vertex maps also
support the general readable and writable traits without changing
the requirements on custom vertex maps.

## F224 · Composed maps

[Example](../examples/compose_property.mojo) · [Tests](../tests/test_compose_property.mojo)

`compose_properties(first, second)` borrows the two maps **in access
order**. The first map's value type must equal the second's key type.
Construction and copies store two pointers in O(1), even for empty
maps. Keep both sources alive and in place until the last view use.

`get(k)` first reads k, propagating absence or errors immediately.
On a hit it passes the resulting key to the second map. The second
read can also be absent or fail. If the second map is writable and
borrowed mutably, `put(k, v^)` takes the same route and assigns v to
that destination, consuming v even on failure. A missing first key
raises before the second map is touched. Missing destination keys
follow that map's assignment rules. Multiple keys may address one
property. Copies share the maps. Each access adds O(1) control work
and one temporary value to the cost of the operations it performs.
