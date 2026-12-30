# Copying directed graphs with stable edge identities

## F369 · Relabel the full graph

`relabel_graph(graph, labels)` borrows a
[DirectedGraph](graph-storage.md) and a permutation of all V
vertex IDs. Entry u gives the **new** ID of old vertex u. Empty
inputs give an empty copy. Reject a wrong length, duplicate,
negative or out-of-range label before examining any adjacency
row. The graph must provide stable counts, valid IDs and O(1)
indexed access. An unrepresentable count, negative degree, bad
endpoint encountered during copying or failed access raises.
No partially built copy escapes and the inputs remain unchanged.

`GraphCopy` owns the resulting CSR snapshot and three maps.
`GraphCopy()` creates an empty result in O(1) time and storage.
The following O(1) accessors also work for empty results.

| Accessor | Meaning |
|---|---|
| `graph()` | Borrow the new CSR, including all retained isolated vertices |
| `labels()` | Borrow the new ID per original vertex, or −1 for omission |
| `vertices()` | Borrow the original vertex at each new ID |
| `positions()` | Borrow the original flat arc position per new flat position |
| `original_edge_count()` | Read the total original arc count |
| `original_position(u, i)` | Map outgoing arc i of new vertex u to an original flat position, raising on either invalid index |

Flat positions start at zero and follow increasing **source**
ID, then outgoing row order. They are distinct even for identical
parallel arcs. A later source edit can change the numbering of
subsequent rows. Use the original snapshot when interpreting these
positions. Views borrow the result until its move, replacement
or destruction. They never borrow the input. Copying a result
duplicates all its storage. Moving takes constant time.

For each old row compute its start as the sum of earlier degrees.
Invert the permutation, then visit the original rows in new vertex
order. Append each translated destination and its original row
start plus local index. Record each row end as the current output
length. This preserves order, loops and multiplicity and pairs each
new edge with its unique original. As in CLRS fourth edition §20.1,
each adjacency list is scanned once. Use O(1+V+E) worst-case time
and result storage for E edges, with O(1+V) working storage.
Allocation failure follows the pinned List. Its dense index storage
is also the stdlib comparison for the maps. The pinned collections
module has no equivalent graph-copy algorithm.
