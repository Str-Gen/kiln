# Pairing heaps with transferable handles

Use `AddressablePairingHeap[T, before]` to combine priority queues
without replacing caller-held handles. See [value heaps](heaps.md)
and [addressable Fibonacci priorities](addressable-storage.md#addressable-priorities)
for related operations. CLRS fourth edition chapter 6 supplies
the heap-order invariant and §19.3 the union-by-rank argument
for ownership. The pairing heap uses ordered child lists and
two passes over the children of a removed root.

## F257 · Meld queues with live handles

[Example](../examples/pairing_meld.mojo) · [Tests](../tests/test_pairing_meld.mojo)

T may be move-only. The nonthrowing strict weak order
`before(a,b)` means a has higher priority. Keep the order and
resident priorities stable between heap operations. Do not reenter
a heap through a comparator or destructor. Ties are unordered.
Use one thread and end all value borrows before mutation, moves
or destruction. Costs below exclude comparator, allocator and
user-defined element costs.

- Construct an empty heap and query `len(heap)` in O(1). The heap
  moves in O(1) preserving all handles. It does not support copying.
- `push(value^)` takes ownership and returns a fresh `PairingHandle[T]`
  in O(1). A handle can be copied in O(1). Use only unmodified handles
  returned by the library. They hold weak references and never keep
  a payload alive. The allocation of a removed node can persist
  until its last handle is dropped.
- `peek()` borrows the top value and `top_handle()` returns its
  handle, both in O(1). `pop()` transfers that value out and
  invalidates its handles. All three raise `PairingHeapError.empty`
  on empty input. Removing a root with d children takes O(1+d)
  link work, worst case O(n), plus ownership release below.
- `target.meld(donor)` transfers all nodes from a distinct mutable
  heap of the same type and empties donor in O(1). Handles from
  either heap now identify entries in target. An empty donor is a
  no-op. No payload moves or copies occur during a meld. Push and
  meld reject live counts above Int.max before changing either heap.
- `contains(handle)` checks both liveness and ownership. Another
  queue's handle or one for a removed entry returns false. Reusing
  a donor never revives or reclaims an old handle.

### Order and lifetime

Link two detached roots by putting the lower-priority one first in
the other's child list. Heap order holds by the choice of winner.
To remove a root, link consecutive pairs of children in list order
and then link the resulting trees from right to left. Use the
detached sibling links for the reverse list, so no work array or
recursion is needed. A node has strong links to its first child
and next sibling. The reverse link to a parent or previous sibling
is weak. Destroy the tree iteratively, detaching each link before
releasing its node.

Each heap owns a root identity. Nodes refer to the identity current
at insertion. On a nonempty meld, join the two identity trees by
rank and give the donor an independent identity. Empty receivers
can swap identities with their donors. A rank increase combines
two groups of equal rank, so a group of rank r has seen at least
2^r identity generations. Ranks strictly increase towards the root.
For g generations in the handle's group, checking a live handle
costs O(1+log g). Expired handles cost O(1). An expired node's weak
reference cannot refer to a new allocation at the same address.

Live storage is O(1+n+u) for n entries and u retained identity
records, plus one node allocation per distinct expired node still
referenced by handles. Releasing a node can also release a chain
of up to O(1+log g) identities, once per identity. Dropping the
heap takes O(1+n+u) work and O(1+log g) stack for identity release,
independent of the pairing tree's height.
