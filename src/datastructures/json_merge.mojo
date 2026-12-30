"""Immutable JSON Merge Patch. See docs/json-merge.md."""

from std.collections import ImmSpan
from .json import JSONError
from .json_edit import _Builder, _past
from .json_equality import _unique
from .json_tree import JSONDocument, JSONKind, JSONAccessError, JSONNumbers


def _object(doc: JSONDocument, i: Int) -> Bool:
    return i >= 0 and doc._nodes[i].kind == JSONKind.object


def _merge(source: JSONDocument, patch: JSONDocument) -> JSONDocument:
    # Both documents have already passed uniqueness checks. Each
    # pair carries one preorder position per input, or a negative
    # sentinel for a missing member or an absent change.
    if not _object(patch, 0):
        return patch.copy()
    var result = _Builder(len(patch))
    var pending = List[Tuple[Int, Int]]()
    pending.append((0, 0))
    while pending:
        var (i, j) = pending.pop()
        if j < 0:
            result.copy_range(source, i, _past(source, i))
            continue
        if not _object(patch, j):
            result.copy_range(patch, j, _past(patch, j))
            continue
        ref node = patch._nodes[j]
        ref changes = patch._branches[node.branch].children
        var start = len(pending)
        var existing = _object(source, i)
        # New names come after surviving names. Schedule them first.
        for k in range(len(changes) - 1, -1, -1):
            var c = changes[k]
            ref change = patch._nodes[c]
            if change.kind != JSONKind.null_value and (
                not existing or source._lookup(i, change.name) < 0
            ):
                pending.append((-1, c))
        if existing:
            ref old = source._branches[source._nodes[i].branch].children
            for k in range(len(old) - 1, -1, -1):
                var child = old[k]
                var c = patch._lookup(j, source._nodes[child].name)
                if c < 0 or patch._nodes[c].kind != JSONKind.null_value:
                    pending.append((child, c))
        result.append(node, node.name, len(pending) - start)
    return result^.finish()


def json_merge_patch(
    source: JSONDocument, patch: JSONDocument
) raises JSONAccessError -> JSONDocument:
    """Apply RFC 7396 to two borrowed roots. Return a detached snapshot.

    Reject duplicate names throughout either input. Null deletes an
    object member. Nonobjects replace a value, including at the root.
    An empty object preserves an object or creates an empty one.
    Expected linear work and linear storage in both input sizes.
    """
    _unique(source, 0)
    _unique(patch, 0)
    return _merge(source, patch)


union JSONMergeError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid JSON or duplicate names in the source or a numbered patch."""

    case json(JSONError)
    case ambiguous_source()
    case ambiguous_patch(Int)


def _validate_source(source: JSONDocument) raises JSONMergeError:
    try:
        _unique(source, 0)
    except:
        raise JSONMergeError.ambiguous_source()


def json_merge_patch(
    source: JSONDocument,
    data: ImmSpan[UInt8, _],
    max_depth: Int = 128,
    *,
    numbers: JSONNumbers = JSONNumbers.lexeme,
) raises JSONMergeError -> JSONDocument:
    """Parse one borrowed UTF-8 patch and merge into a fresh snapshot.

    Reject empty, invalid or ambiguous JSON before checking source
    names. Depth and numeric policy apply to data only. Expected
    linear time and linear storage in both input sizes.
    """
    var patch: JSONDocument
    try:
        patch = JSONDocument(data, max_depth, numbers=numbers)
    except error:
        raise JSONMergeError.json(error)
    _validate_source(source)
    return _merge(source, patch)


def json_merge_patch(
    source: JSONDocument,
    text: StringSpan,
    max_depth: Int = 128,
    *,
    numbers: JSONNumbers = JSONNumbers.lexeme,
) raises JSONMergeError -> JSONDocument:
    """Borrow nonblank text with the byte overload's bounds and errors."""
    return json_merge_patch(source, text.as_bytes(), max_depth, numbers=numbers)


def json_merge_all(
    source: JSONDocument, patches: ImmSpan[JSONDocument, _]
) raises JSONMergeError -> JSONDocument:
    """Apply borrowed patches in order and return an independent result.

    Reject source duplicates first, then the earliest ambiguous patch.
    An empty plan copies the validated input. Expected linear work in
    inputs and executed intermediate sizes. Keep at most two snapshots.
    """
    _validate_source(source)
    var reset = -1
    for i in range(len(patches)):
        try:
            _unique(patches[i], 0)
        except:
            raise JSONMergeError.ambiguous_patch(i)
        if not _object(patches[i], 0):
            reset = i
    if not len(patches):
        return source.copy()
    # The last root replacement overwrites every preceding change.
    var result: JSONDocument
    if reset >= 0:
        result = patches[reset].copy()
    else:
        result = _merge(source, patches[0])
    for i in range(max(0, reset) + 1, len(patches)):
        result = _merge(result, patches[i])
    return result^
