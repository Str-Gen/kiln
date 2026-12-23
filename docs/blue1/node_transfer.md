# D11 · Ordered map node transfer

[Example](../../examples/node_transfer.mojo) · [Native contracts](../../tests/test_node_transfer.mojo)

`source.transfer_to(key, destination)` borrows a search key and needs
exclusive access to two distinct [OrderedMaps](../ordered-map-multiset.md)
of the same type. The stable strict weak order defines matching. Return
`MapTransfer.missing` for an absent source key (including empty source),
even if the destination has the key. Return `MapTransfer.conflict` if
both contain equivalent keys. Neither outcome changes either tree.
Otherwise return `MapTransfer.moved`. The original allocation with its
actual representative and value now belongs exclusively to destination.
The operation never exposes a detached handle. Existing snapshots remain
independent according to element copy semantics.

Worst-case time is O(log(n+2) + log(m+2)) for n source and m destination
entries, plus comparison costs. Scalar transfer uses O(1) scratch with
no allocation, element copy, element move or destruction. Size stays
representable since each live node needs a distinct allocation of more
than two bytes. See CLRS 4th ed., chapters 12 and 13.

## Ownership and repair

Search for the stored source node and the destination insertion point
before changing either tree. No comparison, allocation or raising step
follows. With at most one child, unlink the node, repair the source
and keep the detached allocation. Otherwise unlink the immediate
successor, which has no left child, and perform the same deletion
repair. Rotations can change the victim's position. Read its links
**after** repair, then substitute the successor there, copying only the
links and color and correcting both child backlinks. The in-order
sequence has replaced the victim by its next key, so order is strict.
Topology and black heights are unchanged by substitution.

The detached victim is owned by the transfer until attachment as a red
leaf in the destination. Source repair cannot affect that insertion
position. Insertion repair establishes the destination invariant. Each
tree changes its count just once. Ordinary erase retains its previous
copying contract for two-child deletion. The shared link helpers
introduce no new casts or raw allocation primitives.

## Review and evidence

Drain each of the 5,040 insertion permutations of seven keys by
transferring the current root until empty. Check both Dict models and
both tree audits after each step, including parent links, height and
colors. Run another 5,000 mixed edits and transfers with seed 1101.
An instrumented two-child transfer checks the original node and its
successor by address, and checks comparator-equivalent queries with
unequal payloads. Counters stay at zero through success, missing and
conflict, then show exactly one destruction per payload in the correct
owner. See the [node-handle replay](horizon.md#d11).
