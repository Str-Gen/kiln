"""Owned JSON edit plans. See docs/json-operations.md."""
from std.collections import ImmSpan
from .json_edit import (
    JSONTransferError,
    json_add,
    json_copy,
    json_erase,
    json_move,
    json_replace,
)
from .json_tree import JSONDocument


union JSONEdit(Copyable, Movable):
    """Own a document edit. Resolve paths only when applying the plan.

    The first two cases own a path and value, remove owns one path,
    and transfers own source and destination paths in that order.
    Copying takes O(1+stored bytes and nodes) time and space. Moves
    take O(1). Empty paths name the root.
    """

    case add(String, JSONDocument)
    case replace(String, JSONDocument)
    case remove(String)
    case copy_from(String, String)
    case move_from(String, String)

    def _apply(
        self, doc: JSONDocument
    ) raises JSONTransferError -> JSONDocument:
        match self:
            case .add(path, value):
                try:
                    return json_add(doc, path, value)
                except err:
                    raise JSONTransferError.target(err)
            case .replace(path, value):
                try:
                    return json_replace(doc, path, value)
                except err:
                    raise JSONTransferError.target(err)
            case .remove(path):
                try:
                    return json_erase(doc, path)
                except err:
                    raise JSONTransferError.target(err)
            case .copy_from(source, path):
                return json_copy(doc, source, path)
            case .move_from(source, path):
                return json_move(doc, source, path)


@fieldwise_init
struct JSONBatchError(Equatable, ImplicitlyCopyable, Writable):
    """The first failed edit and the pointer or move rule it violated."""

    var index: Int
    var reason: JSONTransferError

    def __eq__(self, other: Self) -> Bool:
        """Compare zero-based positions and complete reasons in O(1)."""
        return self.index == other.index and self.reason == other.reason

    def write_to(self, mut writer: Some[Writer]):
        """Write the failing position and reason in O(1) bounded fields."""
        writer.write("JSON edit ", self.index, " failed with ", self.reason)


def json_apply(
    doc: JSONDocument, edits: ImmSpan[JSONEdit, _]
) raises JSONBatchError -> JSONDocument:
    """Apply ordered edits atomically, borrowing all inputs without retention.

    Stop at the first failure. Return a detached snapshot, even for an
    empty plan. Time sums the step costs, space is bounded by the largest
    single step. Empty costs O(input size+1) time and space.
    """
    if not edits:
        return doc.copy()
    var i = 0
    try:
        # Apply the first command directly to the caller's document.
        var current = edits[0]._apply(doc)
        i = 1
        while i < len(edits):
            current = edits[i]._apply(current)
            i += 1
        return current^
    except err:
        raise JSONBatchError(i, err)
