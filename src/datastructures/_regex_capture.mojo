"""Ordered tagged Thompson paths for a fixed whole-match interval."""
from std.collections import ImmSpan
from ._regex_compile import (
    _Program,
    RegexError,
    _ACCEPT,
    _FORK,
    _CHOICE,
    _TAG,
    _BEGIN,
    _END,
    _ANY,
)
from .byte_split import ByteRange


@fieldwise_init
struct RegexMatch(Copyable, Movable):
    """Owned absolute byte ranges. Copy in O(g+1) time and space."""

    var _whole: ByteRange
    var _groups: List[ByteRange]

    def whole(self) -> ByteRange:
        """Return the entire matched range, possibly empty, in O(1)."""
        return self._whole

    def group_count(self) -> Int:
        """Count numbered groups, including absent ones, in O(1)."""
        return len(self._groups)

    def group(self, number: Int) raises RegexError -> Optional[ByteRange]:
        """Read a capture in O(1). Zero denotes the whole match.

        Reject indices outside [0,g]. A skipped group returns None.
        """
        if number == 0:
            return self._whole
        if number < 0 or number > len(self._groups):
            raise RegexError.invalid_capture(number)
        var span = self._groups[number - 1]
        if span.start < 0:
            return None
        return span


@fieldwise_init
struct _Thread(Movable):
    var pc: Int
    var spans: List[ByteRange]


struct _Bank(Movable):
    # Reuse a vector per active path across input positions.
    var paths: List[_Thread]
    var live: Int

    def __init__(out self):
        self.paths = List[_Thread]()
        self.live = 0

    def push(mut self, pc: Int, spans: List[ByteRange]):
        if self.live == len(self.paths):
            self.paths.append(_Thread(pc, spans.copy()))
        else:
            ref path = self.paths[self.live]
            path.pc = pc
            for k in range(len(spans)):
                path.spans[k] = spans[k]
        self.live += 1


@fieldwise_init
struct _Edit(ImplicitlyCopyable):
    var index: Int
    var old: ByteRange


struct _CaptureWorkspace(Movable):
    # Reuse allocation high-water marks between disjoint matches.
    var seen: List[Int]
    var stack: List[Tuple[Int, Int]]
    var edits: List[_Edit]
    var current: _Bank
    var following: _Bank

    def __init__(out self, program: _Program, groups: Int):
        self.seen = List[Int](length=len(program.states), fill=-1)
        self.stack = List[Tuple[Int, Int]]()
        self.edits = List[_Edit]()
        self.current = _Bank()
        self.following = _Bank()
        self.current.paths.append(
            _Thread(
                program.entry,
                List[ByteRange](length=groups, fill=ByteRange(-1, -1)),
            )
        )

    def run(
        mut self, program: _Program, data: ImmSpan[UInt8, _], hit: ByteRange
    ) -> Optional[RegexMatch]:
        # Touching hits share a boundary but no state, tags or pending branches.
        ref seen = self.seen
        ref stack = self.stack
        ref edits = self.edits
        ref current = self.current
        ref following = self.following
        for k in range(len(seen)):
            seen[k] = -1
        stack.clear()
        following.live = 0
        current.paths[0].pc = program.entry
        for k in range(len(current.paths[0].spans)):
            current.paths[0].spans[k] = ByteRange(-1, -1)
        current.live = 1
        var i = hit.start
        while current.live:
            var c = Int(data[i]) if i < hit.stop else -1
            for j in range(current.live):
                var pc = current.paths[j].pc
                ref spans = current.paths[j].spans
                edits.clear()
                while True:
                    if seen[pc] != i:
                        seen[pc] = i
                        var step = program.states[pc]
                        var code = step.code
                        if code == _CHOICE or code == _FORK:
                            # First written branch, or greedy repetition body.
                            var greedy = code == _FORK
                            stack.append(
                                (
                                    step.next if greedy else step.other,
                                    len(edits),
                                )
                            )
                            pc = step.other if greedy else step.next
                            continue
                        if code == _TAG:
                            var k = abs(step.other) - 1
                            if len(stack):
                                edits.append(_Edit(k, spans[k]))
                            if step.other > 0:
                                spans[k] = ByteRange(i, i)
                            else:
                                spans[k].stop = i
                            pc = step.next
                            continue
                        if (code == _BEGIN and i == 0) or (
                            code == _END and i == len(data)
                        ):
                            pc = step.next
                            continue
                        if code == _ACCEPT and i == hit.stop:
                            return RegexMatch(hit, spans.copy())
                        if c >= 0 and (
                            code == c
                            or code == _ANY
                            or (
                                code >= 256
                                and program.masks[code - 256].test(c)
                            )
                        ):
                            following.push(step.next, spans)
                    if not len(stack):
                        break
                    var resume = stack.pop()
                    pc = resume[0]
                    while len(edits) > resume[1]:
                        var change = edits.pop()
                        spans[change.index] = change.old
            if i == hit.stop:
                break
            current.live = 0
            swap(current, following)
            i += 1
        return None
