"""Scoped DOT attribute defaults. See docs/read-graphviz.md."""

from .dot_tokens import DOTError, DOTLexer, DOTToken, DOTTokenKind


comptime _K = DOTTokenKind
comptime _Attrs = Dict[String, String]


enum DOTScope(Equatable, ImplicitlyCopyable, Writable):
    """Independent destinations for DOT attributes."""

    case graph
    case node
    case edge

    def _index(self) -> Int:
        if self == DOTScope.graph:
            return 0
        return 1 if self == DOTScope.node else 2


@fieldwise_init
struct _Edit(Copyable, Movable):
    var target: Int
    var key: String
    var old: Optional[String]


struct DOTDefaults(Copyable, Movable):
    """Own three dictionaries with a shared reversible history.

    Costs assume ordinary hashing and exclude copied text. Copies are
    deep including all active scopes. See docs/read-graphviz.md.
    """

    var _maps: Array[_Attrs, 3]
    var _changes: List[_Edit]
    var _marks: List[Int]

    def __init__(out self):
        """Start at the empty root in O(1)."""
        self._maps = {fill_with = lambda i: _Attrs()}
        self._changes = List[_Edit]()
        self._marks = List[Int]()

    def depth(self) -> Int:
        """Count active scopes below the root in O(1)."""
        return len(self._marks)

    def enter(mut self):
        """Inherit all settings in amortized O(1) time and space."""
        self._marks.append(len(self._changes))

    def leave(mut self) raises DOTError:
        """Undo one scope in expected linear time in its changes.

        Reject the root unchanged. Retain storage for future changes.
        """
        if not self._marks:
            raise DOTError.no_parent()
        var mark = self._marks.pop()
        while len(self._changes) > mark:
            var e = self._changes.pop()
            ref dest = self._maps[e.target]
            if e.old:
                var key = String()
                swap(e.key, key)
                dest[key^] = e.old.take()
            else:
                _ = dest.pop(e.key, String())

    def _set(mut self, i: Int, var key: String, var value: String):
        if self._marks:
            self._changes.append(_Edit(i, key.copy(), self._maps[i].get(key)))
        self._maps[i][key^] = value^

    def set(mut self, scope: DOTScope, key: StringSpan, value: StringSpan):
        """Copy even empty text in expected amortized O(1) plus text costs."""
        self._set(scope._index(), String(key), String(value))

    def apply(mut self, scope: DOTScope, attrs: _Attrs):
        """Set each entry, adding a capacity scan. Empty maps have no effect."""
        for pair in attrs.items():
            self._set(scope._index(), pair.key.copy(), pair.value.copy())

    def attributes(self, scope: DOTScope) -> _Attrs:
        """Copy all settings, possibly none, in O(1+capacity+text size)."""
        return self._maps[scope._index()].copy()


struct _DOTInput[width: Int, o: ImmOrigin](Movable):
    var lexer: DOTLexer[Self.o]
    var current: DOTToken

    def __init__(out self, text: StringSpan[Self.o]) raises DOTError:
        var c = DOTLexer(text)
        var first = c.next[Self.width]()
        self.lexer = c^
        self.current = first^

    def take(mut self) raises DOTError -> DOTToken:
        var after = self.lexer.next[Self.width]()
        swap(self.current, after)
        return after^

    def expect(mut self, kind: _K) raises DOTError:
        if self.current.kind != kind:
            raise DOTError.syntax(self.current.start)
        _ = self.take()

    def name(mut self) raises DOTError -> String:
        if self.current.kind != _K.identifier:
            raise DOTError.syntax(self.current.start)
        var token = self.take()
        var value = String()
        swap(value, token.value)
        return value^

    def attrs(mut self) raises DOTError -> _Attrs:
        var result = _Attrs()
        while self.current.kind == _K.left_bracket:
            _ = self.take()
            while self.current.kind != _K.right_bracket:
                var key = self.name()
                self.expect(_K.equal)
                var value = self.name()
                result[key^] = value^
                if (
                    self.current.kind == _K.comma
                    or self.current.kind == _K.semicolon
                ):
                    _ = self.take()
            _ = self.take()
        return result^


def read_dot_attributes[
    o: ImmOrigin, //, width: Int = 1
](text: StringSpan[o]) raises DOTError -> _Attrs:
    """Parse one or more complete bracket groups. Later values win.

    Return owned entries in expected O(1+bytes) time and storage.
    Reject blank or malformed input. Use DOTLexer scan widths.
    """
    var stream = _DOTInput[width, o](text)
    if stream.current.kind != _K.left_bracket:
        raise DOTError.syntax(stream.current.start)
    var result = stream.attrs()
    stream.expect(_K.end)
    return result^
