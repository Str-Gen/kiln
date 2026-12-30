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

## F306 · Copy a subtree

`json_copy(doc, source, path)` first reads a unique existing node,
then adds that value at path under the F305 rules. Resolve both
pointers against the original. Copying an array element to its own
index duplicates it. Copying the root into a descendant is finite
because only original nodes participate. An empty destination
promotes the selected subtree to a document. The old member name
is metadata on its former parent and never accompanies the root.

A source failure raises `JSONTransferError.source(error)` before any
destination validation. A destination failure raises
`JSONTransferError.target(error)`. In each case the payload is the
original pointer error with offsets into the corresponding argument.

The source is one borrowed preorder interval. Attach its first
node under the destination name, then copy its remaining nodes
with their own names. This needs no detached intermediate tree.
The F305 bounds apply with p the sum of both path lengths and d
including the selected subtree depth. The returned document owns
its complete contents.

[Example](../examples/json_copy.mojo) · [Tests](../tests/test_json_copy.mojo)

## F307 · Move a subtree

`json_move(doc, source, path)` reads the source first, then validates
the destination syntax. Identical paths return an independent copy
without changing object order, even for the root. Reject moving into
a proper descendant with `JSONTransferError.descendant()`. This also
rejects moving the root anywhere except the root. A nonroot value
can become the new document by moving to the empty path.

For distinct nonroot paths, remove the source first and then apply
F305 to the remaining document. Destination array indices count
from zero **after removal**. An array of length n now accepts at
most n−1 for a move within the array. Use a final dash to append.
The original tree owns the borrowed value throughout, even if the
new path replaces its former parent. Source and target errors use
the same wrappers as F306 and leave the caller's document untouched.

Valid pointers have a unique token encoding. A proper descendant
starts with the source bytes and a slash at the next byte. This
distinguishes `/a` from `/ab` and `/a~1b` and counts empty tokens.
No pointer is rewritten when an array shifts.

Within one array the implementation can do this in one rebuild.
For an original length n, accept a destination through n−1 after
removal. That last position means append. For an earlier position
j, the next child is the old child j if it preceded the removed
node, and old child j+1 otherwise. Copy complete preorder intervals
in the resulting order. All direct counts and names remain valid.
Different parents still use an intermediate snapshot.

For n input size, s output size, p path bytes and largest object
size m, time is O(1+n+p+s) expected and O((m+1)(1+n+p+s)) worst
case. Space including the intermediate and result is O(1+n+p+s).
All traversal is iterative.

[Example](../examples/json_move.mojo) · [Tests](../tests/test_json_move.mojo)

## F308 · Atomic batches

`JSONEdit` owns its path strings and any value document. Use
`.add(path, value)`, `.replace(path, value)`, `.remove(path)`,
`.copy_from(source, path)` or `.move_from(source, path)`. F338 adds a
[nonmutating test](json-patch.md#f338--testing-an-edit-precondition). Copying
a command costs O(1+stored bytes and nodes) time and space. Moving
one costs O(1). The typed variants cannot omit a required value or
source. Paths are checked when the command runs.

`json_apply(doc, edits)` borrows a span of commands. Each step reads
the previous step's result under F305–F307 or the strict existing
[replace and erase](json-edits.md) rules. Removing the root fails.
A successful empty batch returns a detached copy. A nonempty one
returns the last snapshot. No operation changes the source or
consumes the commands. Only the complete result escapes.

On the first failure, discard the private intermediate document
and raise `JSONBatchError`. Its `index` is zero-based relative to
the supplied span. Its `reason` is a `JSONTransferError` with the
source, target, descendant or test error. A failed pointer in a
single-path command reports a target error. Later commands are never examined.

Inductively each private snapshot equals the valid prefix applied
so far. Retaining at most the current step's input, intermediate
and output bounds temporary space by the largest single step.
Total time is the sum of step costs through the first failure or
completion, with O(1) dispatch per step. Budget for growth when
copying a document into itself repeatedly. For the empty case
copying takes O(n+1) time and space for an input of size n.

[Example](../examples/json_apply.mojo) · [Tests](../tests/test_json_apply.mojo)
