"""Transactional edits of preorder JSON trees. See docs/json-edits.md."""
from std.collections import ImmSpan
from .json_pointer import (
    JSONPointerError,
    json_pointer,
    _index,
    _name,
    _validate,
    _resolve,
    _select,
)
from .json_tree import (
    JSONAccessError,
    JSONDocument,
    JSONKind,
    _DocumentStorage,
    _Node,
    _Branch,
)


def _past(doc: JSONDocument, var i: Int) -> Int:
    # Last descendant ends the subtree's contiguous preorder interval.
    while doc._nodes[i].branch >= 0:
        ref children = doc._branches[doc._nodes[i].branch].children
        if not len(children):
            break
        i = children[len(children) - 1]
    return i + 1


struct _Graft[origin: ImmOrigin](ImplicitlyCopyable, Sized):
    # A complete immutable preorder interval. Never cache a destination ID
    # here, since the containing document can change between edits.
    var doc: Pointer[JSONDocument, Self.origin]
    var first: Int
    var past: Int

    def __init__(out self, ref[Self.origin] doc: JSONDocument, first: Int = 0):
        self.doc = Pointer(to=doc)
        self.first = first
        self.past = _past(doc, first) if first else len(doc)

    def __len__(self) -> Int:
        return self.past - self.first


@fieldwise_init
struct _Parent(ImplicitlyCopyable):
    var branch: Int
    var remaining: Int


struct _Builder(Movable):
    var data: _DocumentStorage
    var parents: List[_Parent]

    def __init__(out self, n: Int):
        self.data = _DocumentStorage(
            List[_Node](capacity=n), List[_Branch](), List[Dict[String, Int]]()
        )
        self.parents = List[_Parent]()

    def append(mut self, node: _Node, name: String, count: Int):
        var index = len(self.data.nodes)
        if self.parents:
            ref parent = self.parents[len(self.parents) - 1]
            ref branch = self.data.branches[parent.branch]
            branch.children.append(index)
            if branch.table >= 0:
                ref table = self.data.tables[branch.table]
                var target = -1 if name in table else index
                table[name.copy()] = target
            parent.remaining -= 1
            if not parent.remaining:
                _ = self.parents.pop()
        var b = -1
        if node.branch >= 0:
            b = len(self.data.branches)
            var slot = -1
            if node.kind == JSONKind.object and count > 1:
                slot = len(self.data.tables)
                self.data.tables.append(Dict[String, Int]())
            self.data.branches.append(_Branch(List[Int](capacity=count), slot))
            if count:
                self.parents.append(_Parent(b, count))
        self.data.nodes.append(
            _Node(node.kind, name.copy(), node.text.copy(), b)
        )

    def copy_range(mut self, doc: JSONDocument, first: Int, past: Int):
        for i in range(first, past):
            ref node = doc._nodes[i]
            var count = 0
            if node.branch >= 0:
                count = len(doc._branches[node.branch].children)
            self.append(node, node.name, count)

    def prefix(
        mut self, doc: JSONDocument, parent: Int, stop: Int, adjust: Int
    ):
        # Only the immediate parent's direct child count changes.
        self.copy_range(doc, 0, parent)
        ref node = doc._nodes[parent]
        self.append(
            node, node.name, len(doc._branches[node.branch].children) + adjust
        )
        self.copy_range(doc, parent + 1, stop)

    def graft(mut self, value: _Graft, name: String):
        ref doc = value.doc[]
        ref root = doc._nodes[value.first]
        var count = 0
        if root.branch >= 0:
            count = len(doc._branches[root.branch].children)
        self.append(root, name, count)
        self.copy_range(doc, value.first + 1, value.past)

    def finish(deinit self) -> JSONDocument:
        debug_assert(not self.parents)
        return JSONDocument(self.data^)


def json_replace(
    doc: JSONDocument, path: StringSpan, value: JSONDocument
) raises JSONPointerError -> JSONDocument:
    """Replace one existing target. Empty path copies the supplied root.

    Follow json_pointer errors. Borrow inputs, preserve both and return a
    separate snapshot. For path length p, removed depth d, output size s
    and largest object m, O(p+d+s+1) expected, O(d+(m+1)(p+s+1)) worst
    time. O(p+s+1) total space.
    """
    var i = json_pointer(doc, path)
    return _replace(doc, i, _Graft(value))


def _detached(value: _Graft) -> JSONDocument:
    if not value.first:
        return value.doc[].copy()
    var builder = _Builder(len(value))
    builder.graft(value, String())
    return builder^.finish()


def _replace(doc: JSONDocument, i: Int, value: _Graft) -> JSONDocument:
    if i == 0:
        return _detached(value)
    var end = _past(doc, i)
    var builder = _Builder(len(doc) - (end - i) + len(value))
    builder.copy_range(doc, 0, i)
    builder.graft(value, doc._nodes[i].name)
    builder.copy_range(doc, end, len(doc))
    return builder^.finish()


def _parent(
    doc: JSONDocument, raw: ImmSpan[UInt8, _]
) raises JSONPointerError -> Tuple[Int, Int]:
    _validate(raw)
    if not raw:
        raise JSONPointerError.no_parent()
    var i = _last_slash(raw)
    return (_resolve(doc, raw[:i]), i + 1)


def _last_slash(raw: ImmSpan[UInt8, _]) -> Int:
    # Nonempty validated pointers always start with a slash.
    var i = len(raw) - 1
    while raw[i] != 47:
        i -= 1
    return i


def _insert(
    doc: JSONDocument, parent: Int, at: Int, value: _Graft, name: String
) -> JSONDocument:
    var builder = _Builder(len(doc) + len(value))
    builder.prefix(doc, parent, at, 1)
    builder.graft(value, name)
    builder.copy_range(doc, at, len(doc))
    return builder^.finish()


def json_insert_member(
    doc: JSONDocument, path: StringSpan, value: JSONDocument
) raises JSONPointerError -> JSONDocument:
    """Append a fresh name at a nonempty pointer to an absent object member.

    The parent must exist. Borrow inputs, preserve both and return a
    separate snapshot. For path length p, output size s and largest
    object m, O(p+s+1) expected, O((p+s+1)(m+1)) worst time. O(p+s+1)
    total space. See docs/json-edits.md for error cases and offsets.
    """
    var raw = path.as_bytes()
    var (parent, start) = _parent(doc, raw)
    ref target = doc._nodes[parent]
    if target.kind != JSONKind.object:
        raise JSONPointerError.not_object(start)
    var name = _name(raw[start:])
    var index = doc._lookup(parent, name)
    if index != -2:
        if index < 0:
            raise JSONPointerError.ambiguous_key(start)
        raise JSONPointerError.key_exists(start)
    return _insert(doc, parent, _past(doc, parent), _Graft(value), name)


def json_insert_element(
    doc: JSONDocument, path: StringSpan, value: JSONDocument
) raises JSONPointerError -> JSONDocument:
    """Insert before an existing index or append by length or dash.

    Require a nonempty pointer whose parent is an array, even if empty.
    Borrow inputs and preserve both. The result is a separate snapshot.
    For path length p, output size s and largest object m, O(p+s+1)
    expected, O((p+s+1)(m+1)) worst time. O(p+s+1) total space.
    """
    var raw = path.as_bytes()
    var (parent, start) = _parent(doc, raw)
    ref target = doc._nodes[parent]
    if target.kind != JSONKind.array:
        raise JSONPointerError.not_array(start)
    return _insert_element(doc, parent, raw[start:], start, _Graft(value))


def _position(
    token: ImmSpan[UInt8, _], start: Int, length: Int
) raises JSONPointerError -> Int:
    if len(token) == 1 and token[0] == 45:
        return length
    var i = _index(token, start)
    if i > length:
        raise JSONPointerError.index_out_of_range(start)
    return i


def _insert_element(
    doc: JSONDocument,
    parent: Int,
    token: ImmSpan[UInt8, _],
    start: Int,
    value: _Graft,
) raises JSONPointerError -> JSONDocument:
    ref target = doc._nodes[parent]
    ref children = doc._branches[target.branch].children
    var i = _position(token, start, len(children))
    var at = children[i] if i < len(children) else _past(doc, parent)
    return _insert(doc, parent, at, value, String())


def json_erase(
    doc: JSONDocument, path: StringSpan
) raises JSONPointerError -> JSONDocument:
    """Remove a unique existing nonroot subtree from a new snapshot.

    Preserve the source and survivor order. Empty path raises no_parent.
    For path length p, removed depth d, output size s and largest object
    m, O(p+d+s+1) expected, O(d+(m+1)(p+s+1)) worst time. O(p+s+1)
    total space.
    """
    var parent, i = _removal(doc, path)
    return _erase(doc, parent, i, _past(doc, i))


def _removal(
    doc: JSONDocument, path: StringSpan
) raises JSONPointerError -> Tuple[Int, Int]:
    var raw = path.as_bytes()
    var parent, start = _parent(doc, raw)
    return parent, _select(doc, parent, raw[start:], start)


def _erase(doc: JSONDocument, parent: Int, i: Int, stop: Int) -> JSONDocument:
    var builder = _Builder(len(doc) - (stop - i))
    builder.prefix(doc, parent, i, -1)
    builder.copy_range(doc, stop, len(doc))
    return builder^.finish()


def json_add(
    doc: JSONDocument, path: StringSpan, value: JSONDocument
) raises JSONPointerError -> JSONDocument:
    """Insert an element, set a member or replace the root on an empty path.

    Require an existing parent for nonroot paths. A final dash appends
    on arrays. Return a detached snapshot without mutating either input.
    For p path bytes, output size s, replaced depth d and largest object
    m, O(p+d+s+1) expected, O(d+(m+1)(p+s+1)) worst time. O(p+s+1) space.
    """
    return _add(doc, path, _Graft(value))


def _add(
    doc: JSONDocument, path: StringSpan, value: _Graft
) raises JSONPointerError -> JSONDocument:
    var raw = path.as_bytes()
    if not raw:
        return _detached(value)
    var parent, start = _parent(doc, raw)
    var kind = doc._nodes[parent].kind
    if kind == JSONKind.array:
        return _insert_element(doc, parent, raw[start:], start, value)
    if kind != JSONKind.object:
        raise JSONPointerError.scalar(start)
    var name = _name(raw[start:])
    var at = doc._lookup(parent, name)
    if at == -1:
        raise JSONPointerError.ambiguous_key(start)
    if at == -2:
        return _insert(doc, parent, _past(doc, parent), value, name)
    return _replace(doc, at, value)


union JSONTransferError(Equatable, ImplicitlyCopyable, Writable):
    """A pointer error, invalid move or failed JSON Patch guard."""

    case source(JSONPointerError)
    case target(JSONPointerError)
    case descendant()
    case comparison(JSONAccessError)
    case test_failed()


def json_copy(
    doc: JSONDocument, source: StringSpan, path: StringSpan
) raises JSONTransferError -> JSONDocument:
    """Copy the selected subtree under the json_add rules.

    Resolve source first. Empty selects the root at either endpoint.
    Both paths borrow the original, even on overlap. Return a detached
    result. For p path bytes, depth sum d, output size s and largest
    object m, O(p+d+s+1) expected, O(d+(m+1)(p+s+1)) worst time.
    O(p+s+1) space. See docs/json-operations.md.
    """
    var index: Int
    try:
        index = json_pointer(doc, source)
    except err:
        raise JSONTransferError.source(err)
    try:
        return _add(doc, path, _Graft(doc, index))
    except err:
        raise JSONTransferError.target(err)


def _relocate(
    value: _Graft, parent: Int, raw: ImmSpan[UInt8, _], start: Int
) raises JSONPointerError -> JSONDocument:
    # Same array. Locate the surviving child which must follow value.
    ref doc = value.doc[]
    ref children = doc._branches[doc._nodes[parent].branch].children
    var size = len(children) - 1
    var pos = _position(raw[start:], start, size)
    var at: Int
    if pos == size:
        at = _past(doc, parent)
    elif children[pos] < value.first:
        at = children[pos]
    else:
        at = children[pos + 1]
    if at == value.past:
        return doc.copy()
    # Only the order changes. The four intervals partition the old
    # preorder, and no direct child count or member name changes.
    var builder = _Builder(len(doc))
    if at < value.first:
        builder.copy_range(doc, 0, at)
        builder.copy_range(doc, value.first, value.past)
        builder.copy_range(doc, at, value.first)
        builder.copy_range(doc, value.past, len(doc))
    else:
        builder.copy_range(doc, 0, value.first)
        builder.copy_range(doc, value.past, at)
        builder.copy_range(doc, value.first, value.past)
        builder.copy_range(doc, at, len(doc))
    return builder^.finish()


def json_move(
    doc: JSONDocument, source: StringSpan, path: StringSpan
) raises JSONTransferError -> JSONDocument:
    """Move a subtree, resolving the destination after source removal.

    Check source even for a no-op. Empty names the root. Reject moving
    into a descendant. Borrow the original and return a detached result.
    For input and output sizes n,s, p path bytes and largest object m,
    O(n+s+p+1) expected, O((m+1)(n+s+p+1)) worst time. O(n+s+p+1)
    total space. See docs/json-operations.md.
    """
    var parent = -1
    var index = 0
    if source:
        try:
            parent, index = _removal(doc, source)
        except err:
            raise JSONTransferError.source(err)
    if source == path:
        return doc.copy()
    var raw = path.as_bytes()
    try:
        _validate(raw)
    except err:
        raise JSONTransferError.target(err)
    # Valid token encodings are unique. Test the complete token boundary
    # before removal, even when the next array element would shift here.
    var n = source.byte_length()
    if n < len(raw) and raw[n] == 47 and path.startswith(source):
        raise JSONTransferError.descendant()
    var value = _Graft(doc, index)
    if not raw:
        return _detached(value)
    debug_assert(parent >= 0)
    try:
        if doc._nodes[parent].kind == JSONKind.array:
            var split = _last_slash(raw)
            var src = source.as_bytes()
            if split == _last_slash(src) and src[:split] == raw[:split]:
                return _relocate(value, parent, raw, split + 1)
        var rest = _erase(doc, parent, index, value.past)
        return _add(rest, path, value)
    except err:
        raise JSONTransferError.target(err)
