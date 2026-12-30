"""Iteratively build one canonical ordered XML property tree."""

from .property_tree import PropertyKind, PropertyTree
from .property_xml import XMLError
from .xml_tokens import XMLLexer, XMLTokenKind, _skip


def _check_room(tree: PropertyTree, limit: Int, at: Int) raises XMLError:
    if len(tree) - 1 >= limit:
        raise XMLError.node_limit(at)


def read_property_xml[
    width: Int = 1
](
    source: StringSpan,
    *,
    max_bytes: Int = 1048576,
    max_nodes: Int = 65536,
    max_depth: Int = 256,
) raises XMLError -> PropertyTree:
    """Parse one XML element and surrounding comments into an owned tree.

    Accept borrowed UTF-8. Reject empty input and negative limits.
    Count element depth from one and nodes excluding the synthetic root.
    Preserve attribute and content order. See docs/property-xml.md
    for the representation and input subset. With b bytes, expected
    O(1+b) time and space, worst-case O(1+b²) time under collisions.
    No recursive descent or partially published tree.
    """
    if max_bytes < 0 or max_nodes < 0 or max_depth < 0:
        raise XMLError.invalid_limit()
    var n = source.byte_length()
    if n > max_bytes:
        raise XMLError.byte_limit(max_bytes)
    var tree = PropertyTree()
    var lexer = XMLLexer(source)
    var seen = False
    var parent = 0
    var depth = 0
    var attrs = -1
    var text = -1
    comptime K = XMLTokenKind
    comptime kind = PropertyKind.automatic
    while True:
        var item = lexer.next[width]()
        if not item:
            break
        ref tok = item.value()
        var at = tok.start
        if tok.kind == K.text or tok.kind == K.cdata:
            if not parent:
                if tok.kind == K.cdata:
                    raise XMLError.outside(at)
                var end = _skip(tok.raw.as_bytes(), 0)
                if end < tok.raw.byte_length():
                    raise XMLError.outside(at + end)
            elif tok.raw:
                # The last text leaf grows across adjacent character data
                # and CDATA. Neither form can decode nonempty text to empty.
                if text < 0:
                    _check_room(tree, max_nodes, at)
                    text = tree._append(parent, "<xmltext>", String(), kind)
                tok._append[width](tree._node(text).value)
            continue
        text = -1
        if tok.kind == K.opening:
            if not parent:
                if seen:
                    raise XMLError.multiple_roots(at)
                seen = True
            if depth >= max_depth:
                raise XMLError.depth_limit(at)
            _check_room(tree, max_nodes, at)
            parent = tree._append(parent, String(tok.name), String(), kind)
            depth += 1
            attrs = -1
        elif tok.kind == K.attribute:
            if attrs < 0:
                _check_room(tree, max_nodes, at)
                attrs = tree._append(parent, "<xmlattr>", String(), kind)
            var key = String(tok.name)
            if tree._first(attrs, key) >= 0:
                raise XMLError.duplicate_attribute(at)
            _check_room(tree, max_nodes, at)
            _ = tree._append(attrs, key^, tok.decoded[width](), kind)
        elif tok.kind == K.closing or tok.kind == K.empty_end:
            if not parent or (
                tok.kind == K.closing and tree._node(parent).key != tok.name
            ):
                raise XMLError.mismatched_close(at)
            parent = tree._node(parent).parent
            depth -= 1
        elif tok.kind == K.comment:
            _check_room(tree, max_nodes, at)
            _ = tree._append(parent, "<xmlcomment>", tok.decoded[width](), kind)
        # Declarations and nonempty start-tag terminators add no nodes.
    if not seen:
        raise XMLError.no_root(n)
    if parent:
        raise XMLError.missing_close(n)
    return tree^
