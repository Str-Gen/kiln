"""Convert between ordered properties and the bounded Kiln INI dialect."""
from std.collections import Set
from .property_tree import PropertyTree, PropertyKind, PropertyError, _Entry
from .record_formats import INIError, parse_ini


def read_property_ini(
    source: StringSpan,
    *,
    max_bytes: Int = 1048576,
    max_line: Int = 65536,
    max_sections: Int = 1024,
    max_entries: Int = 65536,
) raises INIError -> PropertyTree:
    """Parse global entries and named sections in input order.

    Borrow source for this call. Preserve empty sections. Empty input
    yields just a root. Use parse_ini limits, error order and costs.
    The returned tree owns its text, independent of the source.
    """
    var parsed = parse_ini(
        source,
        max_bytes=max_bytes,
        max_line=max_line,
        max_sections=max_sections,
        max_entries=max_entries,
    )
    var tree = PropertyTree()
    # parse_ini installs the global section last. Emit it first
    # and keep the insertion order of both remaining dictionaries.
    var globals = parsed.pop("", Dict[String, String]())
    for item in globals.items():
        _ = tree._append(
            0, item.key.copy(), item.value.copy(), PropertyKind.automatic
        )
    for group in parsed.items():
        var section = tree._append(
            0, group.key.copy(), String(), PropertyKind.object
        )
        for item in group.value.items():
            _ = tree._append(
                section,
                item.key.copy(),
                item.value.copy(),
                PropertyKind.automatic,
            )
    return tree^


def _check_line(text: StringSpan) raises PropertyError:
    if text.strip(" \t") != text or text.find("\r") or text.find("\n"):
        raise PropertyError.unsupported_ini


def _check_name(name: StringSpan, mut seen: Set[String]) raises PropertyError:
    _check_line(name)
    if not name:
        raise PropertyError.unsupported_ini
    var key = String(name)
    if key in seen:
        raise PropertyError.duplicate_key
    seen.add(key^)


def _emit(
    mut output: String, part: StringSpan, limit: Int
) raises PropertyError:
    if part.byte_length() > limit - output.byte_length():
        raise PropertyError.output_limit
    output.write(part)


def _setting(item: _Entry, mut output: String, limit: Int) raises PropertyError:
    if (
        item.children
        or item.kind == PropertyKind.object
        or item.kind == PropertyKind.array
    ):
        raise PropertyError.unsupported_ini
    ref key = item.key
    if (
        key.startswith("[")
        or key.startswith(";")
        or key.startswith("#")
        or key.find("=")
    ):
        raise PropertyError.unsupported_ini
    _check_line(item.value)
    _emit(output, key, limit)
    _emit(output, "=", limit)
    _emit(output, item.value, limit)
    _emit(output, "\n", limit)


def write_property_ini(
    tree: PropertyTree, *, max_bytes: Int = Int.max
) raises PropertyError -> String:
    """Write a complete independent INI string without changing the tree.

    Require a nonnegative byte limit and representable keys and data.
    Global values must precede sections. Reject duplicate siblings,
    nested sections, arrays and lossy whitespace. Empty root gives "".
    Use O(1+b) expected time and storage for b output bytes, O(1+b²)
    time under worst-case hashing.
    """
    if max_bytes < 0:
        raise PropertyError.invalid_limit
    ref root = tree._node(0)
    if (
        root.value
        or root.kind == PropertyKind.text
        or root.kind == PropertyKind.array
    ):
        raise PropertyError.unsupported_ini
    var output = String()
    var names = Set[String]()
    var in_section = False
    for i in root.children:
        ref item = tree._node(i)
        _check_name(item.key, names)
        if item.kind == PropertyKind.object or item.children:
            if (
                item.value
                or item.kind == PropertyKind.array
                or item.kind == PropertyKind.text
                or item.key.find("[")
                or item.key.find("]")
            ):
                raise PropertyError.unsupported_ini
            in_section = True
            _emit(output, "[", max_bytes)
            _emit(output, item.key, max_bytes)
            _emit(output, "]\n", max_bytes)
            var seen = Set[String]()
            for j in item.children:
                ref sub = tree._node(j)
                _check_name(sub.key, seen)
                _setting(sub, output, max_bytes)
        else:
            if in_section:
                raise PropertyError.unsupported_ini
            _setting(item, output, max_bytes)
    return output^
