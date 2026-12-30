# Ordered properties and configuration

A `PropertyTree` owns an unnamed root, a string at every node and an
ordered list of named children. Names can repeat, including the empty
name. A node can have both data and children in memory. Writers check
whether the destination format can represent that combination.

[Positions](../examples/property_tree.mojo) · [Paths](../examples/property_path.mojo) · [INI](../examples/property_ini.mojo) · [JSON](../examples/property_json.mojo) · [INFO](property-info.md) · [Measurements](f-series/review-wave18.md)

## Positions and edits

Create `PropertyTree()` or supply a string and an optional `kind`. Start
at `root()`. Positions are `SlotKey` values that include arena identity
and generation. `contains` tests liveness. Other position operations
raise `PropertyError.invalid_node` for a stale or foreign position
before checking its index. Moving a tree preserves positions. Copying
gives independent storage and fresh positions. `len(tree)` includes the
root. `parent` is empty there. `key` and `value` return owned strings.
`set_value` and `set_kind` leave all positions and children intact.

| Operation | Effect and cost for bounded names |
|---|---|
| `child_count(parent)`, `child(parent, i)` | O(1), zero-based, invalid indices raise `invalid_index` |
| `find(parent, name, occurrence)` | Optional position, default occurrence zero. Negative raises `invalid_index`. Later occurrences scan in order. |
| `append(parent, name, value)` | Return a new position, expected amortized O(1) plus copied text. Value defaults to empty. |
| `insert(parent, i, name, value)` | Insert before i, including at the end. Expected linear in sibling count plus append. |
| `erase(position)` | Invalidate precisely the removed subtree and return its size. Expected linear in sibling count plus removed nodes. `erase_root` protects the root. |

Lists of 32 or more children have an index of the first occurrence of
each name. First matches take expected constant time there. Insertions
in the middle and deletions rebuild the index. Charge for hashing and
comparing key bytes. With adversarial collisions a lookup can scan
the whole list and a rebuild can take quadratic time. The arena can
retain vacant slots. Copying uses expected O(n+b) time and storage for
n live nodes and b string bytes. Destruction, copying and subtree
removal work without a recursive call per level.

## Paths

`PropertyPath("server/listen.port", separator="/")` owns the two names
`server` and `listen.port`. The separator defaults to a dot. Splitting
takes linear time and space for a fixed literal separator. An empty
path denotes the root. An empty separator or an empty component raises
`invalid_path`. Use positions for empty names or names containing a
separator. There is no escape convention.

`resolve(path)` follows the first matching sibling at each step. A miss
ends the search even if another sibling with the same name would work.
`get(path)` returns an optional copy of the value. A present empty string
differs from a miss. `put(path, value)` creates missing components and
sets the first matching node's data. `add(path, value)` creates missing
ancestors and always appends a leaf, rejecting a root path. Both return
positions. Charge one lookup or append per step plus copied bytes.

## INI

`read_property_ini(source)` borrows the source only during the call.
It uses `parse_ini` and its `INIError` diagnostics. The defaults allow
1,048,576 input bytes, 65,536 bytes per line, 1,024 sections and 65,536
entries. Global entries come first. Empty sections survive as explicit
objects. Input order comes from the standard library's ordered keys.

`write_property_ini(tree)` produces `key=value` and `[section]` records
with an LF after each. It discards comments and formatting. The empty
tree writes an empty string. Duplicate siblings raise `duplicate_key`.
`unsupported_ini` covers data at the root or on a section, arrays,
nesting below a section's keys, late global entries and names or values
that would change on parsing. This includes surrounding space or tab,
embedded CR or LF, empty names, brackets in section names and setting
names with `=` or a leading `[`, `#` or `;`. Work and space are expected
linear in the bytes processed, with quadratic worst-case hashing.

## INFO

[INFO reading and writing](property-info.md) preserves data on
internal nodes, literal empty names and repeated siblings. The
in-memory reader rejects directives and owns its output. The writer
requires empty root data and ignores PropertyKind hints. Byte
budgets and error positions are described in the linked contract.

## JSON

`project_json(document)` builds an independent tree in preorder using
`JSONDocument`. Object names and duplicates keep their order, array
elements have empty names. `PropertyKind.object` and `.array` preserve
empty containers. `.text` holds decoded strings, number lexemes, `true`,
`false` and `null`. **All leaf values become JSON strings when written.**
For example, `[2e3,false,"x"]` writes as `["2e3","false","x"]`. Keep
the original document if those scalar types matter. Projection has
the same expected time and storage bounds as copying a tree.

`write_property_json[width](tree)` produces compact UTF-8. An automatic
leaf becomes a string except that an empty automatic root becomes `{}`.
Automatic parents infer an array from all empty keys and an object
from all nonempty keys. Use an explicit object for mixed or empty
object keys. A named array member, text with children, nonempty data on
a container or ambiguous automatic names raise `unsupported_json`.
The default `max_depth=128` counts open containers. Exceeding it raises
`depth_limit`. Escaping accepts byte widths 1 (default), 2, 4, 8, 16, 32
and 64. Work is O(1+n+b) for n nodes and b output bytes. Scratch apart
from output is O(1+depth).

Both writers borrow the tree, take `max_bytes` (default `Int.max`) and
return one complete owned string. Negative limits raise `invalid_limit`.
An over-budget write raises `output_limit` without publishing a prefix.

## F381 · Reverse the children of one node

`tree.reverse_children(parent)` reverses only the direct child
sequence of a live node. No effect with zero or one child.
Every position, parent, value, kind and nested sequence survives.
Duplicate occurrences, path resolution and the first-match index
follow the new order. A stale or foreign parent raises
`PropertyError.invalid_node` before any change.

Reversal permutes the child IDs, leaving each referenced subtree
intact. Rebuilding the first-match table in sequence order picks
the new earliest occurrence for each key. For d siblings and b
bytes of names, expected O(1+d+b) time and O(1+d+b) scratch for
an indexed node. Account separately for comparisons on collisions,
up to O(d²) comparisons. Below the index threshold take O(1+d)
time and O(1) scratch. No descendants need to be traversed.

## F382 · Sort siblings stably

`tree.sort_children(parent)` orders direct children by their
literal names using String comparison. Equal names keep their
relative order, so the first-match index remains valid. The
root is a valid parent. A stale or foreign position raises
`PropertyError.invalid_node` before any work. A row of length
zero or one requires no comparison or callback. Every handle,
parent link, subtree, value and kind survives.

`tree.sort_children(parent, key=project, less=before)` takes an
owned, possibly move-only sorting key from each borrowed name and
value pair, in the original order, once per child when d ≥ 2.
The projection may raise. The tree is unchanged on failure.
External callback effects through the failing pair remain visible.
The comparator borrows two projected keys and must define a
nonraising strict weak ordering. Comparison order is unspecified.
Ties retain their input order. The first-match index is rebuilt
because two children with equal names can have different keys.

Both forms sort d integer positions with the pinned stable merge
sort. Sorting positions instead of moving subtrees preserves
node identity. Use O(1+d log(d+1)) worst-case work for bounded
comparisons plus projection, key destruction and any index rebuild
as in F381. Scratch is O(1+d) positions plus projected keys and
any index storage. Allocation failure follows stdlib List.

## F383 · Erase all children with one name

`tree.erase_children(parent, name)` removes every direct child
with this literal name, including an empty name, together with
its descendants. Return the number of matching direct children.
In contrast, `erase(position)` returns the number of nodes in
one removed subtree. Return zero without any change on an empty
row or a miss. A foreign or stale parent raises
`PropertyError.invalid_node` before any change.

Read the sibling IDs once. The compacted prefix always lists
exactly the survivors of the processed prefix in their old order.
Removed roots head disjoint subtrees. Release each node once with
an explicit stack, invalidating just the removed positions, and
rebuild the parent index once. No other parent links change.
For d direct children, b bytes of their names and r total removed
nodes, use expected O(1+d+b+r) time and O(1+d+b+r) worst-case
scratch, plus destruction costs. Charge extra comparisons for hash
collisions as in F381. The arena can reuse vacant slots.

## F384 · Clone a detached subtree

`tree.clone_subtree(position)` returns a new independent
PropertyTree. Its unnamed root owns the selected node's data
and serialization hint. The incoming name belongs to the old
parent's child list and is omitted. Each descendant keeps its
name, data, kind and sibling order, including repeated names.
Cloning a leaf gives one node. Cloning the root is equivalent to
`tree.copy()`. Stale or foreign positions raise
`PropertyError.invalid_node` without changing the source.

No position is shared between the two trees. Either tree can
be edited, moved or dropped independently. A stack of old and
new parent pairs drives copying, so a deep chain uses no recursive
calls. Append children to each new parent in source order. The
new slot assigned at append points back to the new parent. Defer
the new child pair for processing exactly when it has descendants.
This copies each included node once and no siblings of the selected
root. Expected O(n+b) time and storage for the n copied nodes and
b copied string bytes, plus extra collision comparisons as in F381.
