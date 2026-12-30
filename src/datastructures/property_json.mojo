"""A text projection of parsed JSON, with explicit container hints."""
from .json_tree import JSONDocument, JSONKind
from .json_serializer import _JSONOutput
from .property_tree import PropertyKind, PropertyError, PropertyTree


def project_json(doc: JSONDocument) -> PropertyTree:
    """Copy a parsed document to a tree, preserving order and repeated keys.

    Keep array and object hints, including empty containers. Copy strings
    and number lexemes, map literal values to their lowercase spelling.
    Borrow without mutation. For b text bytes, n nodes and depth d,
    use expected O(n+b) time and result space, O(1+d) traversal scratch.
    """
    var tree = PropertyTree()
    # JSONDocument stores nodes in preorder. Each frame counts the
    # children of a container that have yet to start.
    var stack = List[Tuple[Int, Int]]()
    for i in range(len(doc)):
        ref item = doc._nodes[i]
        var kind = PropertyKind.text
        var value = String()
        if item.kind == JSONKind.object:
            kind = PropertyKind.object
        elif item.kind == JSONKind.array:
            kind = PropertyKind.array
        elif item.kind == JSONKind.true_value:
            value = "true"
        elif item.kind == JSONKind.false_value:
            value = "false"
        elif item.kind == JSONKind.null_value:
            value = "null"
        else:
            value = item.text.copy()
        var at = 0
        if not i:
            tree._node(0).kind = kind
            tree._node(0).value = value^
        else:
            var (parent, left) = stack.pop()
            if left > 1:
                stack.append((parent, left - 1))
            at = tree._append(parent, item.name.copy(), value^, kind)
        if item.branch >= 0:
            var count = len(doc._branches[item.branch].children)
            if count:
                stack.append((at, count))
    return tree^


def _representation(
    tree: PropertyTree, i: Int
) raises PropertyError -> PropertyKind:
    ref item = tree._node(i)
    var kind = item.kind
    if not item.children:
        if kind == PropertyKind.automatic:
            if not i and not item.value:
                return PropertyKind.object
            return PropertyKind.text
        if kind != PropertyKind.text and item.value:
            raise PropertyError.unsupported_json
        return kind
    if item.value or kind == PropertyKind.text:
        raise PropertyError.unsupported_json
    if kind == PropertyKind.object:
        # An explicitly named object can include the empty string as a key.
        return kind
    for j in item.children:
        var seen = PropertyKind.object if tree._node(
            j
        ).key else PropertyKind.array
        if kind == PropertyKind.automatic:
            kind = seen
        elif kind != seen:
            raise PropertyError.unsupported_json
    return kind


@fieldwise_init
struct _Frame(ImplicitlyCopyable):
    var parent: Int
    var object: Bool
    var next: Int


def write_property_json[
    width: Int = 1
](
    tree: PropertyTree, *, max_depth: Int = 128, max_bytes: Int = Int.max
) raises PropertyError -> String:
    """Return compact JSON with quoted leaf values and unchanged input.

    Require nonnegative limits, counting open containers and output bytes.
    Empty automatic root writes {}. Infer arrays from empty names, objects
    from nonempty names. Reject mixtures without an explicit object hint,
    incompatible hints, and combined nonempty data and children.
    Use O(1+n+b) time, O(1+depth) scratch plus O(b) result storage
    for n nodes and b output bytes. No recursive traversal. Use widths
    1, 2, 4, 8, 16, 32 or 64 to scan for unescaped byte groups.
    """
    comptime assert width in (
        1,
        2,
        4,
        8,
        16,
        32,
        64,
    ), "invalid property escape width"
    if max_depth < 0 or max_bytes < 0:
        raise PropertyError.invalid_limit
    var outbuf = _JSONOutput[PropertyError](
        List[UInt8](), max_bytes, PropertyError.output_limit
    )
    var stack = List[_Frame]()
    var at = 0
    while True:
        var kind = _representation(tree, at)
        if kind == PropertyKind.text:
            outbuf.quote[width](tree._node(at).value)
        else:
            if len(stack) == max_depth:
                raise PropertyError.depth_limit
            var obj = kind == PropertyKind.object
            outbuf.put(UInt8(123 if obj else 91))
            stack.append(_Frame(at, obj, 0))
        while stack:
            ref frame = stack[len(stack) - 1]
            ref children = tree._node(frame.parent).children
            if frame.next == len(children):
                outbuf.put(UInt8(125 if frame.object else 93))
                _ = stack.pop()
                continue
            if frame.next:
                outbuf.put(44)
            at = children[frame.next]
            frame.next += 1
            if frame.object:
                outbuf.quote[width](tree._node(at).key)
                outbuf.put(58)
            break
        if not stack:
            return outbuf^.finish()
