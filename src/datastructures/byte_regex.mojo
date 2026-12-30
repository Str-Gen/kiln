"""Byte-oriented regular expressions with leftmost-longest matching."""
from std.collections import ImmSpan
from std.memory import ArcPointer
from std.sys import simd_width_of
from .boyer_moore import BoyerMoorePattern
from .literal_search import literal_matches
from ._regex_compile import (
    _Program,
    RegexError,
    RegexGroup,
    _FORK,
    _CHOICE,
    _TAG,
    _assertion,
    _assertion_holds,
    _BEGIN,
    _END,
    _ANY,
    _ACCEPT,
)
from .byte_split import ByteRange
from ._regex_capture import RegexMatch, _CaptureWorkspace
from ._regex_format import _template, _expand
from ._lane_search import _Equals, _find_lane
from .stable_partition import LanePredicate


comptime _WIDTH = min(64, simd_width_of[UInt8]())


@fieldwise_init
struct _Path(ImplicitlyCopyable):
    var pc: Int
    var origin: Int


@fieldwise_init
struct _EntryBytes(ImplicitlyCopyable, LanePredicate):
    comptime dtype = DType.uint8
    var a: UInt8
    var b: UInt8
    var c: UInt8
    var enabled: Bool

    @inline(.always)
    def add(mut self, x: UInt8, mut count: Int) -> Bool:
        if not count:
            self.a = x
            self.b = x
            self.c = x
        elif x == self.a or x == self.b or x == self.c:
            return True
        elif count == 1:
            self.b = x
        elif count == 2:
            self.c = x
        else:
            return False
        count += 1
        return True

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return x.eq(self.a) | x.eq(self.b) | x.eq(self.c)


def _entry_bytes(
    program: _Program, mut seen: List[Int], mut stack: List[Int]
) -> _EntryBytes:
    # First consuming transitions in this direction. Ignoring anchors
    # only adds candidates. Use an impossible scan position for visits.
    var result = _EntryBytes(0, 0, 0, False)
    stack.append(program.entry)
    var count = 0
    while len(stack):
        var pc = stack.pop()
        if seen[pc] == -2:
            continue
        seen[pc] = -2
        var state = program.states[pc]
        var c = state.code
        if c == _TAG or _assertion(c):
            stack.append(state.next)
        elif c == _CHOICE or c == _FORK:
            stack.append(state.next)
            stack.append(state.other)
        elif 0 <= c < 256:
            if not result.add(UInt8(c), count):
                stack.clear()
                return result
        elif c >= 256 and state.other >= 0:
            # Exactly these two bytes form the compiled literal mask.
            var letter = UInt8(state.other)
            if not result.add(letter, count) or not result.add(
                letter ^ 32, count
            ):
                stack.clear()
                return result
        else:
            # Empty matches, classes and wildcards need the ordinary scan.
            stack.clear()
            return result
    result.enabled = count > 0
    return result


def _scan[
    whole: Bool, collect: Bool
](
    program: _Program,
    data: ImmSpan[UInt8, _],
    start: Int,
    mut hits: List[ByteRange],
) -> Optional[ByteRange]:
    var n = len(data)
    if start < 0 or start > n:
        return None
    if program.required >= 0:
        var byte = _Equals[.uint8](UInt8(program.required))
        if (
            _find_lane[_WIDTH, True, False, False](data[start:], byte)
            == n - start
        ):
            return None
    var size = len(program.states)
    var seen = List[Int](length=size, fill=-1)
    var stack = List[Int](capacity=size)
    var current = List[_Path](capacity=size)
    var following = List[_Path](capacity=size)
    var first: Optional[ByteRange] = None
    var i = n if collect else start
    var bound = n
    var entry = _EntryBytes(0, 0, 0, False)
    comptime if not whole:
        if n - start >= 64:
            entry = _entry_bytes(program, seen, stack)
    while True:
        # The forward pass tries earlier starts first. The reverse pass
        # tries later ends first. The first path to a state dominates.
        if collect or (i == start if whole else not first):
            current.append(_Path(program.entry, i))
        var c = Int(data[i - 1]) if collect and i > start else -1
        comptime if not collect:
            c = Int(data[i]) if i < n else -1
        var best = -1
        for path in current:
            if not collect and not whole and path.origin > bound:
                break
            var pc = path.pc
            while True:
                if seen[pc] != i:
                    seen[pc] = i
                    var step = program.states[pc]
                    var code = step.code
                    if code == _TAG:
                        pc = step.next
                        continue
                    if code == _FORK or code == _CHOICE:
                        stack.append(step.other)
                        pc = step.next
                        continue
                    if _assertion_holds(code, data, i):
                        pc = step.next
                        continue
                    if code == _ACCEPT:
                        if best < 0:
                            best = path.origin
                            bound = best
                    elif c >= 0 and (
                        code == c
                        or code == _ANY
                        or (code >= 256 and program.masks[code - 256].test(c))
                    ):
                        following.append(_Path(step.next, path.origin))
                if not len(stack):
                    break
                pc = stack.pop()
        if best >= 0 and (not whole or i == n):
            comptime if collect:
                hits.append(ByteRange(i, best))
            else:
                first = ByteRange(best, i)
        comptime if collect:
            if i == start:
                break
            i -= 1
        else:
            if i == n or (not len(following) and (whole or first)):
                break
            i += 1
        comptime if not whole:
            # With no continuation, only a new origin could match. Never
            # probe across a live path. Require two idle boundaries (only
            # the newly appended origin) to avoid probing isolated gaps.
            if not len(following) and entry.enabled and len(current) == 1:
                comptime if collect:
                    var offset = _find_lane[_WIDTH, True, True](
                        data[start:i], entry
                    )
                    if offset == i - start:
                        break
                    i = start + offset + 1
                else:
                    i += _find_lane[_WIDTH, True](data[i:], entry)
                    if i == n:
                        break
        current.clear()
        swap(current, following)
    return first


def _plain(program: _Program) -> Bool:
    for i in range(1, len(program.states)):
        var c = program.states[i].code
        if c != _TAG and (c < 0 or c >= 256):
            return False
    return len(program.states) > 1


def _repeat_class(program: _Program, data: ImmSpan[UInt8, _]) -> Optional[Bool]:
    # Whole matches of a single repeated class can scan directly.
    ref states = program.states
    var i = program.entry
    if states[i].code == _BEGIN:
        i = states[i].next
    var optional = states[i].code == _FORK
    var atom = states[i].other if optional else i
    var code = states[atom].code
    if code < 256:
        return None
    var loop = states[atom].next
    if (
        (optional and loop != i)
        or states[loop].code != _FORK
        or states[loop].other != atom
    ):
        return None
    var end = states[loop].next
    if states[end].code == _END:
        end = states[end].next
    if end != 0:
        return None
    ref mask = program.masks[code - 256]
    for c in data:
        if not mask.test(Int(c)):
            return False
    return optional or len(data) > 0


struct ByteRegex(Copyable, Movable):
    """Own a byte pattern with grouping, union, classes and repetition.

    See docs/byte-regex.md for grammar and errors. A query borrows
    its input only for the call. All offsets are byte positions.
    In query bounds m includes any expanded states from counts.
    """

    var _groups: List[RegexGroup]
    var _forward: _Program
    var _reverse: _Program
    var _literal: Optional[ArcPointer[BoyerMoorePattern]]

    def __init__(
        out self,
        pattern: ImmSpan[UInt8, _],
        *,
        ignore_case: Bool = False,
        state_limit: Int = 0,
    ) raises RegexError:
        """Compile m bytes and s emitted states in O(m+s+1) time and space.

        A positive state_limit bounds each program and enables
        counted repetition. Zero keeps the uncounted grammar.
        Reject negative limits. See docs/byte-regex.md for errors.

        When ignore_case is true, fold ASCII letters in literals
        and classes during compilation. Preserve original offsets.
        """
        var groups = List[RegexGroup]()
        self._forward = _Program(
            pattern,
            groups,
            reverse=False,
            ignore_case=ignore_case,
            state_limit=state_limit,
        )
        self._literal = None
        if _plain(self._forward):
            var literal = List[UInt8](capacity=len(self._forward.states) - 1)
            for i in range(1, len(self._forward.states)):
                if self._forward.states[i].code != _TAG:
                    literal.append(UInt8(self._forward.states[i].code))
            self._literal = ArcPointer(BoyerMoorePattern(literal))
            if not len(groups):
                self._forward = _Program()
            self._reverse = _Program()
        else:
            self._reverse = _Program(
                pattern,
                groups,
                reverse=True,
                ignore_case=ignore_case,
                state_limit=state_limit,
            )
        self._groups = groups^

    def __init__(
        out self,
        pattern: StringSpan,
        *,
        ignore_case: Bool = False,
        state_limit: Int = 0,
    ) raises RegexError:
        """Compile UTF-8 bytes with the same rules as a raw pattern."""
        self = Self(
            pattern.as_bytes(), ignore_case=ignore_case, state_limit=state_limit
        )

    def group_count(self) -> Int:
        """Return the number of capture groups in O(1), zero for no groups."""
        return len(self._groups)

    def group_info(self, number: Int) raises RegexError -> RegexGroup:
        """Copy the group metadata in O(1). Require 1 <= number <= group_count.
        """
        if number <= 0 or number > len(self._groups):
            raise RegexError.invalid_capture(number)
        return self._groups[number - 1]

    def capture_full(self, data: ImmSpan[UInt8, _]) -> Optional[RegexMatch]:
        """Capture a whole input, even empty. None if it does not match.

        Own all offsets. For s states, g groups and peak w consuming
        paths, O((n+1)(s+1+gw)) time and O(s+1+gw) auxiliary space.
        """
        var hit = ByteRange(0, len(data))
        if not self.group_count():
            if self.full_match(data):
                return RegexMatch(hit, [])
            return None
        var work = _CaptureWorkspace(self._forward, self.group_count())
        return work.run(self._forward, data, hit)

    def capture_full(self, data: StringSpan) -> Optional[RegexMatch]:
        """Capture the whole UTF-8 byte sequence under the byte-span rules."""
        return self.capture_full(data.as_bytes())

    def full_match(self, data: ImmSpan[UInt8, _]) -> Bool:
        """Match all n bytes in O((n+1)(m+1)) time and O(m+1) space."""
        if self._literal:
            ref pattern = self._literal.value().ptr()[]
            return data == ImmSpan(pattern._forward._pattern)
        if case .some(ok) = _repeat_class(self._forward, data):
            return ok
        var unused = List[ByteRange]()
        return Bool(_scan[True, False](self._forward, data, 0, unused))

    def full_match(self, data: StringSpan) -> Bool:
        """Match the entire UTF-8 byte sequence."""
        return self.full_match(data.as_bytes())

    def find_first(
        self, data: ImmSpan[UInt8, _], start: Int = 0
    ) -> Optional[ByteRange]:
        """Leftmost longest hit at or past start. Invalid starts give None.

        Anchors refer to the full input. O((n+1)(m+1)) time and O(m+1)
        space, including expressions that accept empty substrings.
        """
        if self._literal:
            ref pattern = self._literal.value().ptr()[]
            if case .some(pos) = pattern.find_first[_WIDTH](data, start):
                return ByteRange(pos, pos + len(pattern))
            return None
        var unused = List[ByteRange]()
        return _scan[False, False](self._forward, data, start, unused)

    def find_first(
        self, data: StringSpan, start: Int = 0
    ) -> Optional[ByteRange]:
        """Search UTF-8 bytes without requiring character boundaries."""
        return self.find_first(data.as_bytes(), start)

    def find_all(
        self, data: ImmSpan[UInt8, _], start: Int = 0
    ) -> List[ByteRange]:
        """Own ordered disjoint hits. Invalid starts give an empty list.

        Resume at the end of each hit or one byte after an empty hit.
        Skip empty hits at the end of a preceding match, including at n.
        O((n+1)(m+1)) time and O(m+n+1) space.
        """
        var hits = List[ByteRange]()
        if start < 0 or start > len(data):
            return hits^
        if self._literal:
            ref pattern = self._literal.value().ptr()[]
            for hit in literal_matches[_WIDTH](data[start:], pattern):
                hits.append(ByteRange(start + hit.start, start + hit.stop))
            return hits^
        var candidates = List[ByteRange]()
        _ = _scan[False, True](self._reverse, data, start, candidates)
        var cursor = start
        while len(candidates):
            var hit = candidates.pop()
            if hit.start >= cursor and (not len(hits) or hit.stop > cursor):
                hits.append(hit)
                if hit.start == len(data):
                    break
                cursor = hit.stop
        return hits^

    def find_all(self, data: StringSpan, start: Int = 0) -> List[ByteRange]:
        """Find disjoint matches in UTF-8 bytes."""
        return self.find_all(data.as_bytes(), start)

    def capture_first(
        self, data: ImmSpan[UInt8, _], start: Int = 0
    ) -> Optional[RegexMatch]:
        """Capture the leftmost-longest hit. Invalid starts and misses give None.

        Return owned absolute spans. Same costs as capture_full, plus
        find_first. Empty matches and absolute anchors follow find_first.
        """
        if case .some(hit) = self.find_first(data, start):
            if not self.group_count():
                return RegexMatch(hit, [])
            var work = _CaptureWorkspace(self._forward, self.group_count())
            return work.run(self._forward, data, hit)
        return None

    def capture_first(
        self, data: StringSpan, start: Int = 0
    ) -> Optional[RegexMatch]:
        """Search UTF-8 bytes under the byte-span capture_first rules."""
        return self.capture_first(data.as_bytes(), start)

    def capture_all(
        self, data: ImmSpan[UInt8, _], start: Int = 0
    ) -> List[RegexMatch]:
        """Own all disjoint captures, following find_all even for empty hits.

        Invalid starts return no hits. Add capture_full costs to find_all
        plus O(h(g+1)) owned output for h hits with g groups.
        """
        var hits = self.find_all(data, start)
        var result = List[RegexMatch](capacity=len(hits))
        if not len(hits):
            return result^
        if not self.group_count():
            for hit in hits:
                result.append(RegexMatch(hit, []))
        else:
            var work = _CaptureWorkspace(self._forward, self.group_count())
            for hit in hits:
                # The reverse scan accepts exactly the forward language.
                var found = work.run(self._forward, data, hit)
                result.append(found.take())
        return result^

    def capture_all(self, data: StringSpan, start: Int = 0) -> List[RegexMatch]:
        """Capture on UTF-8 bytes under the byte-span capture_all rules."""
        return self.capture_all(data.as_bytes(), start)

    def replace(
        self,
        data: ImmSpan[UInt8, _],
        replacement: ImmSpan[UInt8, _],
        *,
        first_only: Bool = False,
        limit: Int = Int.max,
    ) raises RegexError -> List[UInt8]:
        """Replace literal byte ranges into a fresh buffer of at most limit bytes.

        Check size before allocating output. Spans may overlap.
        O((n+1)(m+1)+z) time and O(m+n+1) scratch for z output bytes.
        """
        if limit < 0:
            raise RegexError.invalid_limit()
        var hits = List[ByteRange]()
        if first_only:
            if case .some(hit) = self.find_first(data):
                hits.append(hit)
        else:
            hits = self.find_all(data)
        var kept = len(data)
        for hit in hits:
            kept -= len(hit)
        if kept > limit or (
            len(hits) and len(replacement) > (limit - kept) // len(hits)
        ):
            raise RegexError.too_large()
        var output = List[UInt8](capacity=kept + len(hits) * len(replacement))
        var cursor = 0
        for hit in hits:
            output.extend(data[cursor : hit.start])
            output.extend(replacement)
            cursor = hit.stop
        output.extend(data[cursor:])
        return output^

    def replace_groups(
        self,
        data: ImmSpan[UInt8, _],
        replacement: ImmSpan[UInt8, _],
        *,
        first_only: Bool = False,
        limit: Int = Int.max,
    ) raises RegexError -> List[UInt8]:
        """Expand $$, $&, $n and ${n} into fresh bytes, even on empty hits.

        Inputs may alias. Check limit, format and final byte count before
        writing. Missing groups insert nothing. Add O(f+1+ht+z) time and
        O(t+1+z) space to capture search for f format bytes, t parts, h
        hits and z output bytes.
        """
        if limit < 0:
            raise RegexError.invalid_limit()
        var parts = _template(replacement, self.group_count())
        if not len(parts) or (len(parts) == 1 and parts[0].number < 0):
            var start = parts[0].literal.start if len(parts) else 0
            return self.replace(
                data, replacement[start:], first_only=first_only, limit=limit
            )
        var hits = List[RegexMatch]()
        if first_only:
            var first = self.capture_first(data)
            if first:
                hits.append(first.take())
        else:
            hits = self.capture_all(data)
        return _expand(data, replacement, parts, hits, limit)

    def replace_groups(
        self,
        data: StringSpan,
        replacement: StringSpan,
        *,
        first_only: Bool = False,
        limit: Int = Int.max,
    ) raises RegexError -> List[UInt8]:
        """Expand on UTF-8 bytes under the byte-span replace_groups rules."""
        return self.replace_groups(
            data.as_bytes(),
            replacement.as_bytes(),
            first_only=first_only,
            limit=limit,
        )
