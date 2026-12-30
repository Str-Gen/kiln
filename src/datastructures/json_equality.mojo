"""Exact JSON value comparison. See docs/json-patch.md."""

from std.collections import ImmSpan
from .json_edit import _past
from .json_tree import JSONAccessError, JSONDocument, JSONKind, _Node


struct _DecimalParts(ImplicitlyCopyable):
    # Bounds are byte offsets into a validated JSON number. A zero
    # coefficient has no first digit and no meaningful scale.
    var first: Int
    var past: Int
    var shift: Int
    var exponent: Int
    var negative_exponent: Bool

    def __init__(out self, b: ImmSpan[UInt8, _]):
        var n = len(b)
        var i = Int(b[0] == 45)
        var point = n
        var zeros = 0
        self.first = n
        self.past = 0
        while i < n and (b[i] | 32) != 101:
            if b[i] == 46:
                point = i + 1
            elif b[i] == 48:
                zeros += 1
            else:
                self.first = min(i, self.first)
                self.past = i + 1
                zeros = 0
            i += 1
        self.shift = zeros - max(0, i - point)
        self.negative_exponent = False
        if i < n:
            i += 1
            self.negative_exponent = b[i] == 45
            if self.negative_exponent or b[i] == 43:
                i += 1
        self.exponent = i


def _same_number(a: ImmSpan[UInt8, _], b: ImmSpan[UInt8, _]) -> Bool:
    var x = _DecimalParts(a)
    var y = _DecimalParts(b)
    if x.past == 0 or y.past == 0:
        return x.past == y.past
    if (a[0] == 45) != (b[0] == 45):
        return False
    var i = x.first
    var j = y.first
    while i < x.past and j < y.past:
        i += Int(a[i] == 46)
        j += Int(b[j] == 46)
        if a[i] != b[j]:
            return False
        i += 1
        j += 1
    if i != x.past or j != y.past:
        return False
    # Subtract scales right to left. The residual must be a multiple
    # of ten at each column. Never accumulate the full exponents.
    var carry = Int128(x.shift) - Int128(y.shift)
    i = len(a)
    j = len(b)
    while i > x.exponent or j > y.exponent:
        if i > x.exponent:
            i -= 1
            var da = Int128(a[i]) - 48
            carry += -da if x.negative_exponent else da
        if j > y.exponent:
            j -= 1
            var db = Int128(b[j]) - 48
            carry -= -db if y.negative_exponent else db
        if carry % 10 != 0:
            return False
        carry //= 10
    return carry == 0


def _unique(doc: JSONDocument, root: Int) raises JSONAccessError:
    for i in range(root, _past(doc, root)):
        ref node = doc._nodes[i]
        if node.kind == JSONKind.object:
            ref branch = doc._branches[node.branch]
            if branch.table >= 0 and len(doc._tables[branch.table]) != len(
                branch.children
            ):
                raise JSONAccessError.ambiguous_key


def json_equal(
    left: JSONDocument,
    right: JSONDocument,
    *,
    left_node: Int = 0,
    right_node: Int = 0,
) raises JSONAccessError -> Bool:
    """Compare two borrowed subtrees, defaulting to the two roots.

    Reject invalid node IDs and duplicate decoded names in either
    subtree before comparing. Match empty containers by kind, arrays
    in order, objects by name and numbers by exact decimal value.
    Expected linear work and O(1+nodes) space. See docs/json-patch.md.
    """
    left._check(left_node)
    right._check(right_node)
    _unique(left, left_node)
    _unique(right, right_node)
    return _equal_unique(left, right, left_node, right_node)


def _same_leaf(a: _Node, b: _Node) -> Bool:
    return a.text == b.text or (
        a.kind == JSONKind.number
        and _same_number(a.text.as_bytes(), b.text.as_bytes())
    )


def _equal_unique(
    left: JSONDocument, right: JSONDocument, left_node: Int, right_node: Int
) -> Bool:
    # Both roots exist and duplicate names have already been excluded.
    ref xroot = left._nodes[left_node]
    ref yroot = right._nodes[right_node]
    if xroot.kind != yroot.kind:
        return False
    if xroot.branch < 0:
        return _same_leaf(xroot, yroot)
    var pending = List[Tuple[Int, Int]]()
    pending.append((left_node, right_node))
    while pending:
        var (i, j) = pending.pop()
        ref a = left._nodes[i]
        ref b = right._nodes[j]
        if a.kind != b.kind:
            return False
        if a.branch < 0:
            if not _same_leaf(a, b):
                return False
            continue
        ref x = left._branches[a.branch].children
        ref y = right._branches[b.branch].children
        if len(x) != len(y):
            return False
        if a.kind == JSONKind.array:
            for k in range(len(x)):
                pending.append((x[k], y[k]))
        else:
            for child in x:
                var other = right._lookup(j, left._nodes[child].name)
                if other < 0:
                    return False
                pending.append((child, other))
    return True
