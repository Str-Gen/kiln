"""Immutable owned JSON documents. See docs/json.md."""

from std.collections import ImmSpan
from .decimal import parse_decimal
from .json import JSONError, JSONTokenKind, json_tokens, _hex


enum JSONKind(Equatable, ImplicitlyCopyable, Writable):
    """Kinds of values. Object names are metadata on child values."""

    case object
    case array
    case string
    case number
    case true_value
    case false_value
    case null_value


enum JSONDuplicates(Equatable, ImplicitlyCopyable, Writable):
    """Compare decoded names bytewise within each object, in source order."""

    case reject
    case preserve


enum JSONNumbers(Equatable, ImplicitlyCopyable, Writable):
    """Keep number spellings. Finite also requires successful parse_decimal."""

    case lexeme
    case finite


enum JSONAccessError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid node, type, child, member or numeric conversion."""

    case invalid_node
    case not_container
    case invalid_index
    case not_object
    case not_text
    case not_number
    case ambiguous_key
    case missing_key
    case out_of_range


@fieldwise_init
struct _Node(Copyable, Movable):
    var kind: JSONKind
    var name: String
    var text: String
    var branch: Int


@fieldwise_init
struct _Branch(Copyable, Movable):
    var children: List[Int]
    # Only objects with two or more members require a hash table.
    var table: Int


@fieldwise_init
struct _DocumentStorage(Movable):
    # Private transfer type for a complete preorder build.
    var nodes: List[_Node]
    var branches: List[_Branch]
    var tables: List[Dict[String, Int]]


def _quad(bytes: ImmSpan[UInt8, _], at: Int) -> Int:
    var code = 0
    for i in range(4):
        code = 16 * code + _hex(bytes[at + i])
    return code


def _decode(bytes: ImmSpan[UInt8, _]) -> String:
    # Called only on a complete quoted token from the strict validator.
    var start = 1
    var i = start
    var text = String()
    while i < len(bytes) - 1:
        if bytes[i] != 92:
            i += 1
            continue
        # SAFETY: C17 checked UTF-8. Both endpoints abut ASCII delimiters.
        text.write(StringSpan(unsafe_from_utf8=bytes[start:i]))
        var c = bytes[i + 1]
        i += 2
        if c == 117:
            var code = _quad(bytes, i)
            i += 4
            if 0xD800 <= code and code <= 0xDBFF:
                var low = _quad(bytes, i + 2)
                code = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00)
                i += 6
            text.write(chr(code))
        elif c == 98:
            text.write("\b")
        elif c == 102:
            text.write("\f")
        elif c == 110:
            text.write("\n")
        elif c == 114:
            text.write("\r")
        elif c == 116:
            text.write("\t")
        else:
            text.write(chr(Int(c)))
        start = i
    # SAFETY: the final unescaped run has the same boundary guarantee.
    text.write(StringSpan(unsafe_from_utf8=bytes[start:i]))
    return text^


struct JSONDocument(Copyable, Movable, Sized):
    """One owned document with stable, zero-based preorder node indices.

    Root is 0. Indices refer to this document or an identical copy. No input
    views survive. Storage, deep copy and destruction are linear in total
    values plus decoded bytes and numeric spellings. Moves are constant time.
    """

    var _nodes: List[_Node]
    var _branches: List[_Branch]
    var _tables: List[Dict[String, Int]]

    def __init__(out self, var storage: _DocumentStorage):
        self._nodes = List[_Node]()
        self._branches = List[_Branch]()
        self._tables = List[Dict[String, Int]]()
        swap(self._nodes, storage.nodes)
        swap(self._branches, storage.branches)
        swap(self._tables, storage.tables)

    def __init__(
        out self,
        data: ImmSpan[UInt8, _],
        max_depth: Int = 128,
        *,
        duplicates: JSONDuplicates = JSONDuplicates.reject,
        numbers: JSONNumbers = JSONNumbers.lexeme,
    ) raises JSONError:
        """Validate first, then build in source order or raise without publication.

        Same syntax, empty-input and depth errors as json_tokens. Reject
        duplicate decoded keys at the second opening quote unless preserving
        all pairs. Optionally require binary64 conversion with C13's range
        rules, failing at the number start. O(n) expected time, O(n^2) with
        extreme collisions and O(n) space for n bytes, including scratch.
        """
        var tokens = json_tokens(data, max_depth)
        var nodes = List[_Node]()
        var branches = List[_Branch]()
        var tables = List[Dict[String, Int]]()
        var stack = List[Int]()
        var name = String()
        for token in tokens:
            var t = token.kind
            if t == JSONTokenKind.comma or t == JSONTokenKind.colon:
                continue
            if t == JSONTokenKind.object_end or t == JSONTokenKind.array_end:
                _ = stack.pop()
                continue
            var raw = data[token.start : token.end]
            var index = len(nodes)
            if t == JSONTokenKind.key:
                name = _decode(raw)
                ref parent = branches[stack[len(stack) - 1]]
                if not parent.children:
                    # The next node stores this key. Defer the table until
                    # a second name actually needs a duplicate check.
                    continue
                if parent.table < 0:
                    var first = parent.children[0]
                    var names = Dict[String, Int]()
                    names[nodes[first].name.copy()] = first
                    parent.table = len(tables)
                    tables.append(names^)
                var table = parent.table
                if name in tables[table]:
                    if duplicates == JSONDuplicates.reject:
                        raise JSONError.duplicate_key(token.start)
                    tables[table][name.copy()] = -1
                else:
                    # No value can intervene between this name and its child.
                    tables[table][name.copy()] = index
                continue
            if stack:
                branches[stack[len(stack) - 1]].children.append(index)
            var kind = JSONKind.null_value
            var value = String()
            var branch = -1
            if (
                t == JSONTokenKind.object_start
                or t == JSONTokenKind.array_start
            ):
                if t == JSONTokenKind.object_start:
                    kind = JSONKind.object
                else:
                    kind = JSONKind.array
                branch = len(branches)
                stack.append(branch)
                branches.append(_Branch(List[Int](), -1))
            elif t == JSONTokenKind.string:
                kind = JSONKind.string
                value = _decode(raw)
            elif t == JSONTokenKind.number:
                kind = JSONKind.number
                if numbers == JSONNumbers.finite:
                    try:
                        _ = parse_decimal(raw)
                    except:
                        raise JSONError.number_range(token.start)
                # SAFETY: the validator accepts only ASCII number tokens.
                value = String(unsafe_from_utf8=raw)
            elif t == JSONTokenKind.true_value:
                kind = JSONKind.true_value
            elif t == JSONTokenKind.false_value:
                kind = JSONKind.false_value
            nodes.append(_Node(kind, name^, value^, branch))
            name = String()
        self._nodes = nodes^
        self._branches = branches^
        self._tables = tables^

    def __len__(self) -> Int:
        """Total number of values including the root in O(1)."""
        return len(self._nodes)

    def _check(self, node: Int) raises JSONAccessError:
        if node < 0 or node >= len(self):
            raise JSONAccessError.invalid_node

    def kind(self, node: Int) raises JSONAccessError -> JSONKind:
        """Get a valid node's kind in O(1), raising on an invalid index."""
        self._check(node)
        return self._nodes[node].kind

    def child_count(self, node: Int) raises JSONAccessError -> Int:
        """Count direct children in O(1), zero for scalars. Check node first."""
        self._check(node)
        var b = self._nodes[node].branch
        return 0 if b < 0 else len(self._branches[b].children)

    def child(self, node: Int, position: Int) raises JSONAccessError -> Int:
        """Get an array element or object value by zero-based position in O(1).

        Check node, then container kind, then bounds including empty containers.
        """
        self._check(node)
        var b = self._nodes[node].branch
        if b < 0:
            raise JSONAccessError.not_container
        ref children = self._branches[b].children
        if position < 0 or position >= len(children):
            raise JSONAccessError.invalid_index
        return children[position]

    def key(self, node: Int, position: Int) raises JSONAccessError -> String:
        """Copy an object name in O(1+bytes). Check node, object and position.
        """
        if self.kind(node) != JSONKind.object:
            raise JSONAccessError.not_object
        return self._nodes[self.child(node, position)].name.copy()

    def _lookup(self, node: Int, key: String) -> Int:
        # Caller has checked that node names an object.
        ref branch = self._branches[self._nodes[node].branch]
        if branch.table >= 0:
            return self._tables[branch.table].get(key, -2)
        if branch.children:
            var first = branch.children[0]
            if self._nodes[first].name == key:
                return first
        return -2

    def member(self, node: Int, key: String) raises JSONAccessError -> Int:
        """Look up one decoded name. Require a valid object and a unique match.

        Expected O(k+1) time for k name bytes, worst O((k+1)(m+1)) for m
        members with collisions. Missing and ambiguous names differ.
        """
        if self.kind(node) != JSONKind.object:
            raise JSONAccessError.not_object
        var index = self._lookup(node, key)
        if index == -2:
            raise JSONAccessError.missing_key
        if index == -1:
            raise JSONAccessError.ambiguous_key
        return index

    def text(self, node: Int) raises JSONAccessError -> String:
        """Copy decoded string or exact number in O(1+bytes). Check node and type.
        """
        var kind = self.kind(node)
        if kind != JSONKind.string and kind != JSONKind.number:
            raise JSONAccessError.not_text
        return self._nodes[node].text.copy()

    def number(self, node: Int) raises JSONAccessError -> Float64:
        """Convert a number as parse_decimal, checking node, type and range.

        O(bytes) time, O(1) scratch. Preserve negative zero. Nonzero values
        rounding to zero or infinity raise out_of_range.
        """
        if self.kind(node) != JSONKind.number:
            raise JSONAccessError.not_number
        try:
            return parse_decimal(self._nodes[node].text.as_bytes())[0]
        except:
            raise JSONAccessError.out_of_range
