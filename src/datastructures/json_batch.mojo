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
from .json_equality import json_equal
from .json_pointer import json_pointer
from .json_tree import JSONDocument


def json_test(
    doc: JSONDocument, path: StringSpan, value: JSONDocument
) raises JSONTransferError -> Bool:
    """Compare a selected value by exact JSON equality. Empty path means root.

    Borrow all inputs without copying the documents. Return false on a
    mismatch. Report lookup and duplicate-name errors separately. Time
    and space add json_pointer and json_equal costs. See docs/json-patch.md.
    """
    var index: Int
    try:
        index = json_pointer(doc, path)
    except err:
        raise JSONTransferError.target(err)
    try:
        return json_equal(doc, value, left_node=index)
    except err:
        raise JSONTransferError.comparison(err)


union JSONEdit(Copyable, Movable):
    """Own a document edit. Resolve paths only when applying the plan.

    Add, replace and test own a path and value, remove owns one path,
    and transfers own source and destination paths in that order.
    Copying takes O(1+stored bytes and nodes) time and space. Moves
    take O(1). Empty paths name the root.
    """

    case add(String, JSONDocument)
    case replace(String, JSONDocument)
    case test(String, JSONDocument)
    case remove(String)
    case copy_from(String, String)
    case move_from(String, String)

    def _apply(
        self, doc: JSONDocument
    ) raises JSONTransferError -> Optional[JSONDocument]:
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
            case .test(path, value):
                if not json_test(doc, path, value):
                    raise JSONTransferError.test_failed()
                return None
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
    """The first failed edit and its specific reason."""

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
    single step. All-test and empty plans add one O(1+input size) copy.
    """
    var current = Optional[JSONDocument]()
    for i in range(len(edits)):
        try:
            # Tests return no replacement. Keep borrowing the original
            # until the first mutating edit produces a private snapshot.
            var result: Optional[JSONDocument]
            if current:
                result = edits[i]._apply(current.value())
            else:
                result = edits[i]._apply(doc)
            if result:
                current = result^
        except err:
            raise JSONBatchError(i, err)
    if current:
        return current.take()
    return doc.copy()
