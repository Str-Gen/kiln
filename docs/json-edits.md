# Editing an immutable JSON document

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
names, marking repeated names ambiguous. Never carry old indices
into the new tree.

For p path bytes, d levels in the removed subtree, output size s
(nodes plus names and payload bytes), and largest relevant object
size m, time is O(p+d+s+1) expected, O(d+(m+1)(p+s+1)) with hash
collisions. Output storage is O(s+1). Temporary path and builder
space is O(k+h+1) for longest token k and output depth h, excluding
container growth during construction. The root shortcut copies
the value in O(s+1) time and space.
