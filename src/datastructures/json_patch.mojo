"""JSON Patch wire format. See docs/json-patch.md."""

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
