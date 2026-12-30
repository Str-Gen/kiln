# Applying JSON edits

These operations use the [immutable document editor](json-edits.md)
and plain [JSON Pointer](json.md) paths. They accept parsed values
and preserve number spellings, decoded names, member order and
duplicate members. A path through an ambiguous name fails. Each
successful call returns a detached snapshot with new node IDs.
Borrowed inputs and readers remain valid after success or failure.
There is no intermediate serialization or new depth limit.

## F305 · Add at a pointer

`json_add(doc, path, value)` copies a whole document into the
specified position. The empty path returns an independent copy
of value. For all other paths resolve an existing parent. An
object appends a missing name or replaces a unique member in
place. A dash names the literal key `-`. An array inserts before
a canonical decimal index and appends on its length or a final
dash. It never pads gaps. A scalar parent raises
`JSONPointerError.scalar` at the final token. Escape validation
and other errors follow `json_pointer`, including byte offsets.

The parent kind determines the single edit. Insertion increments
one direct child count. Replacement keeps that count and skips
the entire former subtree in preorder. Rebuilding the ordered
nodes and object indices uses the [same invariant](json-edits.md)
for both. Inputs may alias, including adding a document to itself.

For p path bytes, maximum object size m, output size s counting
nodes and stored text, and depth d of a replaced subtree, time is
O(1+p+d+s) expected and O(d+(m+1)(p+s+1)) worst case with hash
collisions. Total extra space is O(p+s+1), including the result.

[Example](../examples/json_add.mojo) · [Tests](../tests/test_json_add.mojo)
