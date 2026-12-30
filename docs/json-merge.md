# JSON Merge Patch

[JSON documents](json.md) · [JSON Patch](json-patch.md) · [References](references.md#json-merge-patch)

## F389 · Merge a document

`json_merge_patch(source, patch)` borrows two JSONDocument values
and returns a new document using [RFC 7396 section 2](https://www.rfc-editor.org/rfc/rfc7396#section-2).
A scalar or array replaces the entire value. This includes a null
patch at the root and nulls inside replacement arrays. An object
patch treats any nonobject target as an empty object, then merges
by decoded member name. A null member removes the matching entry
if present. An object member merges recursively, even when absent.
An empty object leaves an object unchanged and converts any other
value to an empty object.

Surviving members keep their positions relative to each other.
New names append in patch order. Preserve number spellings and
array order. Both inputs must have unique decoded names in every
object, even inside arrays or branches that would disappear.
Duplicates raise `JSONAccessError.ambiguous_key` before publishing
a result. Sharing or aliasing inputs is safe. No input positions
or borrows are invalidated. Output positions belong to the result.

For N total nodes and string bytes, use O(1+N) expected time
and O(1+N) storage including the output. Hash collisions can
raise work to O(1+N²). The explicit work stack pairs at most
one old value and one change per member. In each object, schedule
new names and then retained names in reverse so the preorder
builder consumes them in output order. Each copied subtree spans
a disjoint interval. Its last-child walk and copy together cost
linear work in that subtree. There is no recursive call stack.
Allocation failure follows the pinned collections.

## F390 · Merge UTF-8 input

`json_merge_patch(source, text, max_depth=128, numbers=JSONNumbers.lexeme)`
accepts a borrowed StringSpan or byte span in place of the patch
document. Supply the numeric policy by keyword. Parse one JSON
value first, including across unaligned byte spans. Blank or
malformed input, invalid UTF-8, duplicate names, depth errors and
numeric policy failures raise `JSONMergeError.json(error)` with
the [document parser](json.md) offsets relative to the span.
Depth zero allows a scalar. A negative limit is invalid. The
limit and finite-number check apply only to the supplied patch.

After parsing, an ambiguous source raises
`JSONMergeError.ambiguous_source()`. The result owns all storage
and retains no references to either input. No partial edits are
visible on failure. Use the same merge rules and bounds as F389
with the supplied byte length included in N.

## F391 · Apply a sequence of merge patches

`json_merge_all(source, patches)` borrows a document and a span of
documents. Return a detached snapshot equivalent to applying each
patch in order. With no patches, return a copy of the validated
source. All existing borrows and IDs stay valid in their original
documents. Check decoded names in the source first, then in every
patch in order. Report `JSONMergeError.ambiguous_source()` or
`JSONMergeError.ambiguous_patch(index)` using the first failing
zero-based position in the span. Never return partial results.

A nonobject patch replaces the root. Start the actual work at
the last such patch, if present, after validating even the skipped
prefix. A null member in a later object patch is still a deletion.
In particular, deleting then recreating a member can change both
its position and its children. Merging all the patches into one
object first would lose this effect.

For total input size N (nodes and string bytes) and I the sum
of intermediate sizes in the executed suffix, expected time is
O(1+N+I), with a conservative O(1+(N+I)²) bound on collisions.
Peak extra storage is linear in the largest input or intermediate
document, including scratch and the returned result. The function
keeps only the current and next snapshots while editing.
