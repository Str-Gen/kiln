"""Compile forward and reverse Thompson automata for byte expressions."""
from std.collections import BitSet, ImmSpan
from std.sys import size_of
from ._ascii_digits import _digits
from .byte_split import ByteRange


union RegexError(Equatable, ImplicitlyCopyable, Writable):
    """Pattern errors use zero-based input byte offsets. See docs/byte-regex.md.
    """

    case escape(Int)
    case bad_count(Int)
    case bad_class(Int)
    case bad_range(Int)
    case group(Int)
    case empty_branch(Int)
    case quantifier(Int)
    case unsupported(Int)
    case too_large()
    case invalid_limit()
    case invalid_capture(Int)
    case invalid_reference(Int)


@fieldwise_init
struct RegexGroup(ImplicitlyCopyable):
    """Pattern byte range including parentheses, plus enclosing group or zero.
    """

    var pattern: ByteRange
    var parent: Int


comptime _ACCEPT = -1
comptime _FORK = -2
comptime _BEGIN = -3
comptime _END = -4
comptime _ANY = -5
comptime _CHOICE = -6
comptime _TAG = -7
comptime _BOUNDARY = -8
comptime _NONBOUNDARY = -9
comptime _JUMP = -10


@inline(.always)
def _word(c: Int) -> Bool:
    return 48 <= c <= 57 or 65 <= c <= 90 or 97 <= c <= 122 or c == 95


@inline(.always)
def _assertion(code: Int) -> Bool:
    return (
        code == _BEGIN
        or code == _END
        or code == _BOUNDARY
        or code == _NONBOUNDARY
        or code == _JUMP
    )


@inline(.always)
def _assertion_holds(code: Int, data: ImmSpan[UInt8, _], i: Int) -> Bool:
    if code == _BOUNDARY or code == _NONBOUNDARY:
        # i is absolute even in the reverse and capture passes.
        var left = i > 0 and _word(Int(data[i - 1]))
        var right = i < len(data) and _word(Int(data[i]))
        return (left != right) == (code == _BOUNDARY)
    return (
        code == _JUMP
        or (code == _BEGIN and i == 0)
        or (code == _END and i == len(data))
    )


@fieldwise_init
struct _State(ImplicitlyCopyable):
    # Nonnegative codes are literal bytes or 256 + class index.
    var code: Int
    var next: Int
    # Second branch, signed tag, original folded letter or -1.
    var other: Int


@fieldwise_init
struct _Fragment(ImplicitlyCopyable):
    # The next fields of unpatched states form a singly linked list.
    var entry: Int
    var head: Int
    var tail: Int
    var required: Int


struct _Frame(ImplicitlyCopyable):
    var opened: Int
    var number: Int
    var begin: Int
    var emit_tags: Bool
    var choices: _Fragment
    var sequence: _Fragment

    def __init__(
        out self,
        opened: Int,
        number: Int = 0,
        emit_tags: Bool = False,
        begin: Int = 0,
    ):
        self.number = number
        self.emit_tags = emit_tags
        self.begin = begin
        self.opened = opened
        self.choices = _Fragment(-1, -1, -1, -1)
        self.sequence = self.choices


def _escaped(p: ImmSpan[UInt8, _], mut i: Int) raises RegexError -> Int:
    var start = i
    i += 1
    if i == len(p):
        raise RegexError.escape(start)
    var c = Int(p[i])
    i += 1
    match c:
        case 116:
            return 9
        case 110:
            return 10
        case 118:
            return 11
        case 102:
            return 12
        case 114:
            return 13
        case 120:
            if len(p) - i < 2:
                raise RegexError.escape(start)
            var h = _digits[1](p[i])
            var l = _digits[1](p[i + 1])
            if h >= 16 or l >= 16:
                raise RegexError.escape(start)
            i += 2
            return Int(h) * 16 + Int(l)
        case _:
            var low = c | 32
            if low == 100 or low == 115 or low == 119:
                return c + 256
            if 33 <= c <= 126 and not (48 <= c <= 57 or 97 <= low <= 122):
                return c
            raise RegexError.escape(start)


def _special(mut mask: BitSet[256], key: Int):
    var low = key | 32
    for i in range(256):
        var yes = (9 <= i <= 13 or i == 32) if low == 115 else (
            _word(i) if low == 119 else 48 <= i <= 57
        )
        if yes != (key < 97):
            mask.set(i)


def _member(p: ImmSpan[UInt8, _], mut i: Int) raises RegexError -> Int:
    if p[i] == 92:
        return _escaped(p, i)
    if p[i] == 91:
        raise RegexError.unsupported(i)
    i += 1
    return Int(p[i - 1])


def _class(
    p: ImmSpan[UInt8, _], mut i: Int, ignore_case: Bool
) raises RegexError -> BitSet[256]:
    var start = i
    i += 1
    var negative = i < len(p) and p[i] == 94
    i += Int(negative)
    var mask = BitSet[256]()
    if i == len(p) or p[i] == 93:
        raise RegexError.bad_class(start)
    while i < len(p) and p[i] != 93:
        var c = _member(p, i)
        if i + 1 < len(p) and p[i] == 45 and p[i + 1] != 93:
            var at = i
            i += 1
            var last = _member(p, i)
            if c > last or last >= 256:
                raise RegexError.bad_range(at)
            for x in range(c, last + 1):
                mask.set(x)
        elif c >= 256:
            _special(mask, c - 256)
        else:
            mask.set(c)
    if i == len(p):
        raise RegexError.bad_class(start)
    i += 1
    if ignore_case:
        # Expand the positive membership before complementing it.
        for x in range(65, 91):
            if mask.test(x) or mask.test(x + 32):
                mask.set(x)
                mask.set(x + 32)
    if negative:
        mask.toggle_all()
    return mask^


def _quantifier(c: UInt8) -> Bool:
    return c == 42 or c == 43 or c == 63


def _decimal_count(
    p: ImmSpan[UInt8, _], mut i: Int, opening: Int
) raises RegexError -> Int:
    var start = i
    var x = 0
    while i < len(p) and 48 <= p[i] <= 57:
        var digit = Int(p[i]) - 48
        if x > (Int.max - digit) // 10:
            raise RegexError.too_large()
        x = 10 * x + digit
        i += 1
    if i == start:
        raise RegexError.bad_count(opening)
    return x


def _counts(
    p: ImmSpan[UInt8, _], mut i: Int
) raises RegexError -> Tuple[Int, Int]:
    var opening = i
    i += 1
    var low = _decimal_count(p, i, opening)
    var high = low
    if i < len(p) and p[i] == 44:
        i += 1
        if i < len(p) and p[i] == 125:
            high = -1
        else:
            high = _decimal_count(p, i, opening)
            if high < low:
                raise RegexError.bad_count(opening)
    if i == len(p) or p[i] != 125:
        raise RegexError.bad_count(opening)
    i += 1
    return (low, high)


struct _Program(Copyable, Movable):
    var states: List[_State]
    var masks: List[BitSet[256]]
    var entry: Int
    var required: Int

    def _atom(
        mut self, p: ImmSpan[UInt8, _], mut i: Int, ignore_case: Bool
    ) raises RegexError -> _Fragment:
        var c = Int(p[i])
        if c == 91:
            c = 256 + len(self.masks)
            self.masks.append(_class(p, i, ignore_case))
        elif c == 92 and i + 1 < len(p) and (p[i + 1] == 98 or p[i + 1] == 66):
            c = _BOUNDARY if p[i + 1] == 98 else _NONBOUNDARY
            i += 2
        elif c == 92:
            c = _escaped(p, i)
            if c >= 256:
                var mask = BitSet[256]()
                _special(mask, c - 256)
                c = 256 + len(self.masks)
                self.masks.append(mask^)
        else:
            if c == 93 or c == 123 or c == 125:
                raise RegexError.unsupported(i)
            if _quantifier(p[i]):
                raise RegexError.quantifier(i)
            if c == 94:
                c = _BEGIN
            elif c == 36:
                c = _END
            elif c == 46:
                c = _ANY
            i += 1
        var folded = -1
        if ignore_case and 97 <= (c | 32) <= 122:
            folded = c
            var letters = BitSet[256]()
            letters.set(c)
            letters.set(c ^ 32)
            c = 256 + len(self.masks)
            self.masks.append(letters^)
        var n = len(self.states)
        self.states.append(_State(c, -1, folded))
        return _Fragment(n, n, n, c if 0 <= c < 256 else -1)

    def _link(mut self, a: _Fragment, to: Int):
        var k = a.head
        while k >= 0:
            var following = self.states[k].next
            self.states[k].next = to
            k = following

    def _choice(mut self, frame: _Frame) -> _Fragment:
        var a = frame.choices
        var b = frame.sequence
        if a.entry < 0:
            return b
        var n = len(self.states)
        self.states.append(_State(_CHOICE, a.entry, b.entry))
        self.states[a.tail].next = b.head
        return _Fragment(
            n, a.head, b.tail, a.required if a.required == b.required else -1
        )

    def _group(mut self, a: _Fragment, number: Int) -> _Fragment:
        # Positive opens, negative closes. Both are epsilon transitions.
        var n = len(self.states)
        self.states.append(_State(_TAG, a.entry, number))
        self.states.append(_State(_TAG, -1, -number))
        self._link(a, n + 1)
        return _Fragment(n, n + 1, n + 1, a.required)

    def _repeat(mut self, a: _Fragment, op: UInt8, grouped: Bool) -> _Fragment:
        var n = len(self.states)
        self.states.append(_State(_FORK, -1, a.entry))
        if op == 63:
            self.states[a.tail].next = n
            return _Fragment(n, a.head, n, -1)
        self._link(a, n)
        if grouped and op == 42:
            # Separate entry and loop decisions let a nullable body
            # participate once at entry without revisiting a state.
            self.states.append(_State(_FORK, -1, a.entry))
            self.states[n].next = n + 1
            return _Fragment(n + 1, n, n + 1, -1)
        return _Fragment(
            a.entry if op == 43 else n, n, n, a.required if op == 43 else -1
        )

    def _counted(
        mut self,
        atom: _Fragment,
        begin: Int,
        low: Int,
        high: Int,
        grouped: Bool,
        limit: Int,
    ) raises RegexError -> _Fragment:
        # Everything emitted since the opening token belongs to this
        # fragment. Its pending links have not yet been patched.
        var size = len(self.states) - begin
        if high == 0:
            # Keep the original charge against the budget, even for
            # nested zero counts. No capture inside this body can fire.
            self.states[begin] = _State(_JUMP, -1, -1)
            return _Fragment(begin, begin, begin, -1)
        var copies = high if high >= 0 else max(1, low)
        var forks = high - low if high >= 0 else 1 + Int(low == 0 and grouped)
        var available = limit - len(self.states)
        if forks > available or copies - 1 > (available - forks) // size:
            raise RegexError.too_large()

        # Copy the unpatched template before joining any two pieces.
        # Only branches use other as a state ID. Group numbers and
        # byte-class indices are shared by all copies.
        for j in range(1, copies):
            var delta = j * size
            for index in range(begin, begin + size):
                var state = self.states[index]
                if state.next >= 0:
                    state.next += delta
                if state.code == _CHOICE or state.code == _FORK:
                    state.other += delta
                self.states.append(state)

        var result = atom
        for j in range(copies):
            var delta = j * size
            var piece = _Fragment(
                atom.entry + delta,
                atom.head + delta,
                atom.tail + delta,
                atom.required,
            )
            if high < 0 and j == copies - 1:
                piece = self._repeat(piece, UInt8(43 if low else 42), grouped)
            elif j >= low:
                piece = self._repeat(piece, 63, grouped)
            if not j:
                result = piece
            else:
                self._link(result, piece.entry)
                result.head = piece.head
                result.tail = piece.tail
        return result

    def __init__(out self):
        self.states = List[_State]()
        self.masks = List[BitSet[256]]()
        self.entry = 0
        self.required = -1

    def __init__(
        out self,
        p: ImmSpan[UInt8, _],
        mut groups: List[RegexGroup],
        *,
        reverse: Bool,
        ignore_case: Bool,
        state_limit: Int,
    ) raises RegexError:
        # Without counts there are at most 2m+1 states, m classes
        # and m frames. Counts have a separate checked state budget.
        if state_limit < 0:
            raise RegexError.invalid_limit()
        var limit = min(
            state_limit if state_limit else Int.max,
            Int.max // size_of[_State](),
        )
        if len(p) >= Int.max // size_of[_Frame]():
            raise RegexError.too_large()
        self = Self()
        self.states.append(_State(_ACCEPT, -1, -1))
        if not len(p):
            return
        var stack = List[_Frame]()
        var frame = _Frame(-1)
        var i = 0
        while i < len(p):
            var begin = len(self.states)
            if begin > limit:
                raise RegexError.too_large()
            var c = p[i]
            if c == 123 and state_limit:
                raise RegexError.quantifier(i)
            if c == 40:
                stack.append(frame)
                var bare = len(p) - i >= 3 and p[i + 1] == 63 and p[i + 2] == 58
                # A noncapturing frame inherits the nearest enclosing
                # capture. Reverse scanning needs no capture tags.
                if not reverse and not bare:
                    groups.append(RegexGroup(ByteRange(i, i), frame.number))
                    frame = _Frame(i, len(groups), True, begin)
                else:
                    frame = _Frame(i, frame.number, False, begin)
                i += 3 if bare else 1
                continue
            if c == 124:
                if frame.sequence.entry < 0:
                    raise RegexError.empty_branch(i)
                frame.choices = self._choice(frame)
                frame.sequence = _Fragment(-1, -1, -1, -1)
                i += 1
                continue
            var term: _Fragment
            if c == 41:
                if not len(stack):
                    raise RegexError.group(i)
                if frame.sequence.entry < 0:
                    raise RegexError.empty_branch(i)
                begin = frame.begin
                term = self._choice(frame)
                if frame.emit_tags:
                    groups[frame.number - 1].pattern.stop = i + 1
                    term = self._group(term, frame.number)
                frame = stack.pop()
                i += 1
            else:
                term = self._atom(p, i, ignore_case)
            if i < len(p) and (
                _quantifier(p[i]) or (state_limit and p[i] == 123)
            ):
                if c != 41 and _assertion(self.states[term.entry].code):
                    raise RegexError.quantifier(i)
                var grouped = c == 41 and not reverse
                if p[i] == 123:
                    var low, high = _counts(p, i)
                    term = self._counted(term, begin, low, high, grouped, limit)
                else:
                    term = self._repeat(term, p[i], grouped)
                    i += 1
            # A literal required by either side of concatenation is
            # necessary for a match. Union only keeps a common byte.
            if frame.sequence.required < 0:
                frame.sequence.required = term.required
            if frame.sequence.entry < 0:
                frame.sequence = term
            elif reverse:
                self._link(term, frame.sequence.entry)
                frame.sequence.entry = term.entry
            else:
                self._link(frame.sequence, term.entry)
                frame.sequence.head = term.head
                frame.sequence.tail = term.tail
        if len(stack):
            raise RegexError.group(frame.opened)
        if frame.sequence.entry < 0:
            raise RegexError.empty_branch(len(p) - 1)
        var all = self._choice(frame)
        if len(self.states) > limit:
            raise RegexError.too_large()
        self._link(all, 0)
        self.entry = all.entry
        self.required = all.required
