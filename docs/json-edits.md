# Editing an immutable JSON document

See [ordered edit batches](json-operations.md) for combined add, copy,
move and transactional application.

Each operation borrows [JSONDocument](json.md) inputs and a plain
[JSON Pointer](json.md) and returns a fresh, independent document.
Reacquire preorder IDs on the new document. IDs, outstanding reads
and serializers on the inputs remain valid, even after an error.
A replacement or insertion accepts an entire parsed document as its
value. It may alias the source. Keep member order, decoded strings,
preserved duplicate keys and exact number spellings. Depth, number
conversion and duplicate rejection are parse-time options. Edits
do not reparse or apply a new depth limit.

## F233 · Replace at an existing pointer

[Example](../examples/json_replace.mojo) · [Tests](../tests/test_json_replace.mojo)

`json_replace(doc, path, value)` requires a unique existing target.
The empty path replaces the root. Replacing an object member keeps
its key and position. Array length is unchanged. Empty containers
are valid targets. All failures, including a final dash on an
array, use the same `JSONPointerError` cases and byte offsets as
`json_pointer`. Finish validating the path before copying.

A subtree is a contiguous preorder interval. Follow the last child
repeatedly to find its final node. Feed the prefix, value and suffix
to one iterative builder. Each container declares its number of
children. A pending frame counts the remaining direct children and
closes as soon as the last one attaches. Earlier sibling subtrees
have already exhausted their own counts. Therefore each next node
attaches to the correct parent. Rebuild object tables from decoded
names, marking repeated names ambiguous. A declared count of zero
or one needs no table. Lookup can compare the only possible key
directly. Reevaluate that choice after each edit. Never carry old indices
into the new tree.

For p path bytes, d levels in the removed subtree, output size s
(nodes plus names and payload bytes), and largest relevant object
size m, time is O(p+d+s+1) expected, O(d+(m+1)(p+s+1)) with hash
collisions. Output storage is O(s+1). Temporary path and builder
space is O(k+h+1) for longest token k and output depth h, excluding
container growth during construction. The root shortcut copies
the value in O(s+1) time and space.

## F234 · Insert a new member

[Example](../examples/json_insert_member.mojo) · [Tests](../tests/test_json_insert_member.mojo)

`json_insert_member(doc, path, value)` uses the last pointer token
as the new object key. Validate all escapes first. Resolve the parent
as a read, require an object, decode the final name once and require
absence. Append to the object's ordered entries. The empty key, dash,
decimal strings, embedded NUL and non-ASCII names are ordinary keys.
A bare slash inserts the empty name on the root object.

The empty path raises `JSONPointerError.no_parent()`. A nonobject
parent gives `not_object`. Existing unique and duplicate names give
`key_exists` and `ambiguous_key` respectively. These errors point at
the start of the final token. Intermediate failures retain the normal
pointer errors. No missing intermediate parent is created.

Insert the new subtree just past the parent's former descendants.
Increasing only its child count by one holds that frame open until
the appended node arrives. Apply the F233 bounds with d = 0, since
the original descendants are all part of the output.

## F235 · Insert an array element

[Example](../examples/json_insert_element.mojo) · [Tests](../tests/test_json_insert_element.mojo)

`json_insert_element(doc, path, value)` inserts before the array
element named by the final token. For length n accept all canonical
decimal indices in [0,n]. Both n and a final dash append, including
on an empty array. A dash on an intermediate array still means
`past_end`. Validate escapes first. An empty path gives `no_parent`,
and a nonarray parent gives `not_array` at the final token start.
Retain ordinary JSON Pointer errors for intermediate steps,
malformed or overflowing indices, and indices greater than n.

For insertion before an existing element, the child's preorder index
is the split point. For append use the end of the parent's subtree.
As in F234 change only one direct count. The suffix keeps its order
after the new element. Time and space follow F234.

## F236 · Erase one subtree

[Example](../examples/json_erase.mojo) · [Tests](../tests/test_json_erase.mojo)

`json_erase(doc, path)` removes one existing array element or unique
object member with all of its descendants. Preserve the relative order
of every survivor. Removing the last child leaves an empty container.
Reject an empty path with `no_parent()`, since a document must retain
a root. Otherwise require a successful pointer read, including the
usual rules for dash and ambiguous names. Read errors leave the input
untouched. No intermediate containers are removed automatically.

Use the F233 bounds. Reduce the parent's direct count by one before
copying its remaining children. Omit the target's contiguous subtree.
A removed array element shifts the subsequent indices down by one.
A removed object key is absent from the newly built lookup table.
