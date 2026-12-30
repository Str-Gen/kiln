"""Bounded serialization of canonical XML property trees."""

from .property_tree import PropertyKind, PropertyTree
from .property_xml import XMLError
from .xml_tokens import _name_end
from ._xml_text import _xml, _valid_xml


@fieldwise_init
struct _Output(Movable, Writer):
    var text: String
    var limit: Int
    var failed: Bool

    def write_string(mut self, string: StringSpan):
        # Writer is non-raising. Latch failure until the current field ends.
        if (
            self.failed
            or string.byte_length() > self.limit - self.text.byte_length()
        ):
            self.failed = True
        else:
            self.text.write(string)

    def finish(deinit self) -> String:
        return self.text^

    def check(self) raises XMLError:
        if self.failed:
            raise XMLError.output_limit()

    def escape[
        width: Int, attribute: Bool
    ](mut self, text: StringSpan) raises XMLError:
        if text.byte_length() > self.limit - self.text.byte_length():
            raise XMLError.output_limit()
        if not _valid_xml[width](text):
            raise XMLError.invalid_tree()
        _xml[attribute, width](self, text)
        self.check()


def _validate_name(name: StringSpan) raises XMLError:
    if not name or _name_end(name, 0) != name.byte_length():
        raise XMLError.invalid_tree()


def _attributes[
    width: Int
](mut out: _Output, tree: PropertyTree, group: Int) raises XMLError:
    ref attrs = tree._node(group)
    if (
        attrs.kind != PropertyKind.automatic
        or attrs.value
        or not attrs.children
    ):
        raise XMLError.invalid_tree()
    for i in attrs.children:
        ref field = tree._node(i)
        if field.kind != PropertyKind.automatic or field.children:
            raise XMLError.invalid_tree()
        _validate_name(field.key)
        if tree._first(group, field.key) != i:
            raise XMLError.invalid_tree()
        out.write(" ", field.key, '="')
        out.escape[width, True](field.value)
        out.write('"')
        out.check()


def write_property_xml[
    width: Int = 1
](
    tree: PropertyTree, *, declaration: Bool = True, max_bytes: Int = Int.max
) raises XMLError -> String:
    """Return one compact XML document. Borrow the tree without mutation.

    Require the ordered element, attribute and content representation
    returned by read_property_xml. Reject empty trees, invalid shapes,
    illegal characters and negative or exceeded byte caps. Expected
    O(1+nodes+bytes) time, quadratic under hash collisions. O(1+depth)
    scratch plus output. See docs/property-xml.md for the exact subset.
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid XML width"
    if max_bytes < 0:
        raise XMLError.invalid_limit()
    if tree._node(0).value or tree._node(0).kind != PropertyKind.automatic:
        raise XMLError.invalid_tree()
    var out = _Output(String(), max_bytes, False)
    if declaration:
        out.write('<?xml version="1.0" encoding="utf-8"?>\n')
        out.check()
    var seen = False
    var parent = 0
    var child = 0
    var resume = List[Int]()
    while True:
        ref ids = tree._node(parent).children
        if child == len(ids):
            if not parent:
                break
            out.write("</", tree._node(parent).key, ">")
            out.check()
            child = resume.pop()
            parent = tree._node(parent).parent
            continue
        var i = ids[child]
        child += 1
        ref node = tree._node(i)
        if node.kind != PropertyKind.automatic:
            raise XMLError.invalid_tree()
        if node.key == "<xmlcomment>":
            if (
                node.children
                or not _valid_xml[width](node.value)
                or node.value.endswith("-")
                or node.value.find("--")
                or node.value.find("\r")
            ):
                raise XMLError.invalid_tree()
            out.write("<!--", node.value, "-->")
            out.check()
        elif node.key == "<xmltext>":
            if (
                not parent
                or node.children
                or not node.value
                or (
                    child >= 2 and tree._node(ids[child - 2]).key == "<xmltext>"
                )
            ):
                raise XMLError.invalid_tree()
            out.escape[width, False](node.value)
        else:
            if node.value or (not parent and seen):
                raise XMLError.invalid_tree()
            _validate_name(node.key)
            seen = True
            out.write("<", node.key)
            out.check()
            var next_child = 0
            if (
                node.children
                and tree._node(node.children[0]).key == "<xmlattr>"
            ):
                _attributes[width](out, tree, node.children[0])
                next_child = 1
            if next_child == len(node.children):
                out.write("/>")
            else:
                out.write(">")
                resume.append(child)
                child = next_child
                parent = i
            out.check()
    if not seen:
        raise XMLError.invalid_tree()
    return out^.finish()
