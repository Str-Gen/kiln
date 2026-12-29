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
