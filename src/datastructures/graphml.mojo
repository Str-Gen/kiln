"""Typed GraphML output. See docs/graphml.md."""
from std.memory import ArcPointer


def _check_xml(text: StringSpan) raises:
    for cp in text.codepoints():
        var c = Int(cp)
        if (
            c == 0xFFFE
            or c == 0xFFFF
            or (c < 32 and c != 9 and c != 10 and c != 13)
        ):
            raise Error("invalid GraphML character")


def _xml[attribute: Bool](mut writer: Some[Writer], text: StringSpan):
    # Prevalidated UTF-8. Only cut next to single-byte ASCII characters.
    var raw = text.as_bytes()
    var start = 0
    for i in range(len(raw)):
        var c = raw[i]
        if c == 38:
            writer.write(text[byte=start:i], "&amp;")
        elif c == 60:
            writer.write(text[byte=start:i], "&lt;")
        elif c == 62:
            writer.write(text[byte=start:i], "&gt;")
        elif c == 34:
            writer.write(text[byte=start:i], "&quot;")
        elif c == 39:
            writer.write(text[byte=start:i], "&apos;")
        elif c == 13:
            writer.write(text[byte=start:i], "&#13;")
        elif attribute and c == 9:
            writer.write(text[byte=start:i], "&#9;")
        elif attribute and c == 10:
            writer.write(text[byte=start:i], "&#10;")
        else:
            continue
        start = i + 1
    writer.write(text[byte=start:])


enum GraphMLScope(Equatable, ImplicitlyCopyable, Writable):
    """The kind of record that can carry a declared property."""

    case graph
    case node
    case edge


def _domain(scope: GraphMLScope) -> String:
    if scope == GraphMLScope.node:
        return "node"
    if scope == GraphMLScope.edge:
        return "edge"
    return "graph"


def _type_name[T: AnyType]() -> String:
    comptime if T == String:
        return "string"
    elif T == Bool:
        return "boolean"
    elif T == Int32:
        return "int"
    elif T == Int64 or T == Int:
        return "long"
    elif T == Float32:
        return "float"
    elif T == Float64:
        return "double"
    else:
        comptime assert False, "unsupported GraphML key type"


@fieldwise_init
struct GraphMLKey[T: AnyType](Copyable, Movable):
    """Typed key. Copies retain the namespace token in O(1), even after a move.
    """

    var _owner: ArcPointer[UInt8]
    var _index: Int
    var _scope: GraphMLScope

    def id(self) -> Int:
        """Return the immutable zero-based declaration index in O(1)."""
        return self._index

    def scope(self) -> GraphMLScope:
        """Return the declared property domain in O(1)."""
        return self._scope


struct GraphMLSchema(Movable, Sized, Writable):
    """Append-only key declarations with distinct scopes and stable IDs."""

    var _owner: ArcPointer[UInt8]
    var _fields: Dict[Tuple[String, String], String]

    def __init__(out self):
        """Start empty with a fresh identity in O(1)."""
        self._owner = ArcPointer(UInt8(0))
        self._fields = Dict[Tuple[String, String], String]()

    def __len__(self) -> Int:
        """Return the number of registered keys in O(1)."""
        return len(self._fields)

    def add[
        T: AnyType
    ](mut self, scope: GraphMLScope, var name: String) raises -> GraphMLKey[T]:
        """Consume a nonempty XML-compatible name. Return a new typed key.

        A duplicate scoped name or invalid text raises without insertion.
        Existing keys remain valid. Expected amortized O(1) table work
        plus text validation, comparison and hashing costs.
        """
        if not name.byte_length():
            raise Error("empty GraphML attribute name")
        _check_xml(name)
        var key = (_domain(scope), name^)
        if key in self._fields:
            raise Error("duplicate GraphML attribute name")
        var index = len(self)
        self._fields[key^] = _type_name[T]()
        return GraphMLKey[T](self._owner, index, scope)

    def write_to(self, mut writer: Some[Writer]):
        """Append declarations in O(1+output bytes). Empty emits nothing."""
        var index = 0
        for item in self._fields.items():
            writer.write(
                '  <key id="key', index, '" for="', item.key[0], '" attr.name="'
            )
            _xml[True](writer, item.key[1])
            writer.write('" attr.type="', item.value, '" />\n')
            index += 1
