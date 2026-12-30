"""JSON Patch wire format. See docs/json-patch.md."""

from std.collections import ImmSpan
from .json_serializer import JSONSerializer, _JSONOutput
from .json import JSONError
from .json_batch import JSONEdit
from .json_edit import _detached, _Graft
from .json_equality import _unique
from .json_pointer import JSONPointerError, _validate
from .json_tree import JSONDocument, JSONDuplicates, JSONKind


enum JSONPatchField(Equatable, ImplicitlyCopyable, Writable):
    """The operation member being validated. Source denotes the from member."""

    case op
    case path
    case source
    case value


union JSONPatchError(Equatable, ImplicitlyCopyable, Writable):
    """JSON syntax or the first malformed command, numbered from zero."""

    case json(JSONError)
    case invalid_limit()
    case output_limit()
    case expected_array()
    case operation(Int)
    case unknown_operation(Int)
    case missing(Int, JSONPatchField)
    case duplicate(Int, JSONPatchField)
    case not_string(Int, JSONPatchField)
    case pointer(Int, JSONPatchField, JSONPointerError)
    case ambiguous_value(Int)


comptime _F = JSONPatchField
comptime _E = JSONPatchError


def _required[field: _F](doc: JSONDocument, node: Int, i: Int) raises _E -> Int:
    comptime name = "op" if field == _F.op else (
        "path" if field
        == _F.path else ("from" if field == _F.source else "value")
    )
    var child = doc._lookup(node, String(name))
    if child == -2:
        raise _E.missing(i, field)
    if child == -1:
        raise _E.duplicate(i, field)
    comptime if field != _F.value:
        if doc._nodes[child].kind != JSONKind.string:
            raise _E.not_string(i, field)
    return child


def _check_path(i: Int, field: _F, path: String) raises _E:
    try:
        _validate(path.as_bytes())
    except err:
        raise _E.pointer(i, field, err)


def _pointer[
    field: _F
](doc: JSONDocument, node: Int, i: Int) raises _E -> String:
    var j = _required[field](doc, node, i)
    ref path = doc._nodes[j].text
    _check_path(i, field, path)
    return path.copy()


def _check_value(i: Int, doc: JSONDocument, root: Int) raises _E:
    try:
        _unique(doc, root)
    except:
        raise _E.ambiguous_value(i)


def _decode(doc: JSONDocument, node: Int, i: Int) raises _E -> JSONEdit:
    if doc._nodes[node].kind != JSONKind.object:
        raise _E.operation(i)
    var which = _required[_F.op](doc, node, i)
    ref word = doc._nodes[which].text
    if word == "remove":
        return JSONEdit.remove(_pointer[_F.path](doc, node, i))
    if word == "move" or word == "copy":
        var target = _pointer[_F.path](doc, node, i)
        var source = _pointer[_F.source](doc, node, i)
        if word == "move":
            return JSONEdit.move_from(source^, target^)
        return JSONEdit.copy_from(source^, target^)
    if word != "add" and word != "replace" and word != "test":
        raise _E.unknown_operation(i)
    var path = _pointer[_F.path](doc, node, i)
    var root = _required[_F.value](doc, node, i)
    _check_value(i, doc, root)
    var value = _detached(_Graft(doc, root))
    if word == "add":
        return JSONEdit.add(path^, value^)
    if word == "replace":
        return JSONEdit.replace(path^, value^)
    return JSONEdit.test(path^, value^)


def json_decode_patch(
    doc: JSONDocument,
) raises JSONPatchError -> List[JSONEdit]:
    """Decode a borrowed array, returning owned commands in array order.

    Ignore unrelated fields. Reject malformed or repeated required fields,
    invalid pointer syntax and ambiguous values. Empty arrays give no edits.
    Expected linear work and space in input size. See docs/json-patch.md.
    """
    if doc._nodes[0].kind != JSONKind.array:
        raise _E.expected_array()
    ref commands = doc._branches[doc._nodes[0].branch].children
    var edits = List[JSONEdit](capacity=len(commands))
    for i in range(len(commands)):
        edits.append(_decode(doc, commands[i], i))
    return edits^


def json_decode_patch(
    text: StringSpan, max_depth: Int = 128
) raises JSONPatchError -> List[JSONEdit]:
    """Read one UTF-8 patch and return owned commands. Reject blank text.

    Validate JSON with the supplied depth limit first. Expected O(1+bytes)
    time and space. Same operation checks as the document overload.
    """
    var doc: JSONDocument
    try:
        doc = JSONDocument(
            text.as_bytes(), max_depth, duplicates=JSONDuplicates.preserve
        )
    except err:
        raise _E.json(err)
    return json_decode_patch(doc)


comptime _Sink = _JSONOutput[JSONPatchError]


def _begin[
    width: Int
](mut out: _Sink, i: Int, word: StringSpan, path: String) raises _E:
    _check_path(i, _F.path, path)
    out.literal('{"op":"')
    out.literal(word)
    out.literal('","path":')
    out.quote[width](path)


def _with_value[
    width: Int
](
    mut out: _Sink, i: Int, word: StringSpan, path: String, value: JSONDocument
) raises _E:
    _begin[width](out, i, word, path)
    _check_value(i, value, 0)
    out.literal(',"value":')
    if value._nodes[0].kind == JSONKind.string:
        out.quote[width](value._nodes[0].text)
        return
    var serializer = JSONSerializer(value)
    while not serializer.done():
        out.put(serializer._next())


def _transfer[
    width: Int
](
    mut out: _Sink, i: Int, word: StringSpan, path: String, source: String
) raises _E:
    _begin[width](out, i, word, path)
    _check_path(i, _F.source, source)
    out.literal(',"from":')
    out.quote[width](source)


def json_encode_patch[
    width: Int = 1
](
    edits: ImmSpan[JSONEdit, _], *, max_bytes: Int = Int.max
) raises JSONPatchError -> String:
    """Encode borrowed commands as compact JSON. Empty plans yield [].

    Validate pointer syntax and reject ambiguous values or a negative
    limit. Never return partial output. Use powers of two through 64.
    Linear work in input plus output, O(depth+width) scratch beyond
    output storage. See docs/json-patch.md.
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid patch width"
    if max_bytes < 0:
        raise _E.invalid_limit()
    var out = _Sink(List[UInt8](), max_bytes, _E.output_limit())
    out.put(91)
    for i in range(len(edits)):
        if i:
            out.put(44)
        match edits[i]:
            case .add(path, value):
                _with_value[width](out, i, "add", path, value)
            case .replace(path, value):
                _with_value[width](out, i, "replace", path, value)
            case .test(path, value):
                _with_value[width](out, i, "test", path, value)
            case .remove(path):
                _begin[width](out, i, "remove", path)
            case .move_from(source, path):
                _transfer[width](out, i, "move", path, source)
            case .copy_from(source, path):
                _transfer[width](out, i, "copy", path, source)
        out.put(125)
    out.put(93)
    return out^.finish()
