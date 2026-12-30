"""JSON Pointer evaluation for reads and edits. See docs/json.md."""

from std.collections import ImmSpan
from .json_tree import JSONAccessError, JSONDocument, JSONKind


union JSONPointerError(Equatable, ImplicitlyCopyable, Writable):
    """Pointer errors with zero-based byte offsets into the original path.

    A missing initial slash is at zero. Invalid escapes name the tilde.
    Invalid indices and arithmetic overflow name the offending digit or
    byte, or the end of an empty token. Other failures name the start of
    the token, immediately after its slash.
    """

    case missing_slash()
    case invalid_escape(Int)
    case invalid_index(Int)
    case index_overflow(Int)
    case index_out_of_range(Int)
    case past_end(Int)
    case missing_key(Int)
    case ambiguous_key(Int)
    case scalar(Int)
    case no_parent()
    case not_object(Int)
    case not_array(Int)
    case key_exists(Int)


def _name(raw: ImmSpan[UInt8, _]) -> String:
    # Input is an entire UTF-8 token with validated ~0 and ~1 escapes.
    var name = String()
    var start = 0
    var i = 0
    while i < len(raw):
        if raw[i] != 126:
            i += 1
            continue
        # SAFETY: token boundaries, tildes and escape tails are ASCII.
        name.write(StringSpan(unsafe_from_utf8=raw[start:i]))
        if raw[i + 1] == 48:
            name.write("~")
        else:
            name.write("/")
        i += 2
        start = i
    # SAFETY: the final run is bounded by ASCII or the end of the path.
    name.write(StringSpan(unsafe_from_utf8=raw[start:]))
    return name^


def _index(raw: ImmSpan[UInt8, _], start: Int) raises JSONPointerError -> Int:
    if not raw:
        raise JSONPointerError.invalid_index(start)
    if len(raw) == 1 and raw[0] == 45:
        raise JSONPointerError.past_end(start)
    if len(raw) > 1 and raw[0] == 48:
        raise JSONPointerError.invalid_index(start + 1)
    var result = 0
    for i in range(len(raw)):
        var digit = Int(raw[i]) - 48
        if digit < 0 or digit > 9:
            raise JSONPointerError.invalid_index(start + i)
        if result > (Int.max - digit) // 10:
            raise JSONPointerError.index_overflow(start + i)
        result = 10 * result + digit
    return result


def json_pointer(
    doc: JSONDocument, path: StringSpan
) raises JSONPointerError -> Int:
    """Resolve a plain JSON Pointer to a stable node in an immutable document.

    Empty path selects root. Check the initial slash and all tilde escapes
    before navigation. Decode ~0 and ~1 once, require unique object members
    and zero-based decimal array indices with no redundant leading zeros.
    A lone dash on arrays cannot be read. No fragment or percent decoding.
    Borrow without mutation or retention. For p path bytes, maximum token
    length k and largest visited object m, expected O(p+1) time, worst
    O((p+1)(m+1)) with hash collisions and O(k+1) temporary space.
    """
    var bytes = path.as_bytes()
    _validate(bytes)
    return _resolve(doc, bytes)


def _validate(bytes: ImmSpan[UInt8, _]) raises JSONPointerError:
    if not bytes:
        return
    if bytes[0] != 47:
        raise JSONPointerError.missing_slash()
    for i in range(1, len(bytes)):
        if bytes[i] == 126 and (
            i + 1 == len(bytes) or (bytes[i + 1] != 48 and bytes[i + 1] != 49)
        ):
            raise JSONPointerError.invalid_escape(i)


def _resolve(
    doc: JSONDocument, bytes: ImmSpan[UInt8, _]
) raises JSONPointerError -> Int:
    # Called only on complete, validated pointers or token prefixes.
    var node = 0
    var end = 0
    while end < len(bytes):
        var start = end + 1
        end = start
        while end < len(bytes) and bytes[end] != 47:
            end += 1
        node = _select(doc, node, bytes[start:end], start)
    return node


def _select(
    doc: JSONDocument, node: Int, token: ImmSpan[UInt8, _], start: Int
) raises JSONPointerError -> Int:
    var kind = doc._nodes[node].kind
    if kind == JSONKind.object:
        try:
            return doc.member(node, _name(token))
        except err:
            if err == JSONAccessError.ambiguous_key:
                raise JSONPointerError.ambiguous_key(start)
            # By induction node denotes an existing object.
            raise JSONPointerError.missing_key(start)
    elif kind == JSONKind.array:
        # Decoding any escape yields a non-digit. Reject at the tilde.
        var index = _index(token, start)
        ref children = doc._branches[doc._nodes[node].branch].children
        if index >= len(children):
            raise JSONPointerError.index_out_of_range(start)
        return children[index]
    else:
        raise JSONPointerError.scalar(start)
