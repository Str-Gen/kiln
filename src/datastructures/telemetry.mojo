"""Bounded two-channel telemetry with absolute byte offsets."""

from std.collections import ImmSpan
from .kmp import KMPMatcher
from .decimal import parse_decimal
from .statistics import RunningStats


enum TelemetryError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid reader usage. These errors precede any input consumption."""

    case invalid_limit
    case finished
    case offset_overflow


enum TelemetryStatus(Equatable, ImplicitlyCopyable, Writable):
    """Outcome for a single record. Only accepted updates both moments."""

    case accepted
    case too_long
    case invalid_number
    case out_of_range
    case expected_comma
    case trailing_data
    case moment_failure


@fieldwise_init
struct TelemetryEvent(ImplicitlyCopyable):
    """One owned record result at absolute bytes [start,next), including LF.

    On success offset equals next and x,y are the parsed readings. Failure
    zeroes both values. Offset identifies the field start for number or
    moment errors, the missing comma, first trailing byte or first byte
    over the limit. Resume at next in all cases. O(1) value operations.
    """

    var status: TelemetryStatus
    var start: Int
    var next: Int
    var offset: Int
    var x: Float64
    var y: Float64


def _reading(
    data: ImmSpan[UInt8, _]
) raises TelemetryStatus -> Tuple[Float64, Int]:
    try:
        return parse_decimal(data)
    except err:
        if case .out_of_range(_) = err:
            raise TelemetryStatus.out_of_range
        raise TelemetryStatus.invalid_number


struct TelemetryReader(Copyable, Movable):
    """Parse lines of two comma-separated finite decimals in chunk order.

    Own the incomplete record and matched boundaries. Snapshots copy up
    to limit bytes in O(limit+1) worst-case work. Move in O(1). No input
    references or callbacks are retained. See docs/workloads.md.
    """

    var _lines: KMPMatcher[UInt8]
    var _pending: List[UInt8]
    var _limit: Int
    var _start: Int
    var _closed: Bool
    var _x: RunningStats
    var _y: RunningStats

    def __init__(out self, limit: Int = 4096) raises TelemetryError:
        """Reserve limit bytes for a line before LF, counting an optional CR.

        Require limit>=0 and sufficient memory. O(limit+1) space and O(1)
        initialization work apart from allocation. No readings initially.
        """
        if limit < 0:
            raise TelemetryError.invalid_limit
        var delimiter: List[UInt8] = [10]
        self._lines = KMPMatcher[UInt8](delimiter)
        self._pending = List[UInt8](capacity=limit)
        self._limit = limit
        self._start = 0
        self._closed = False
        self._x = RunningStats()
        self._y = RunningStats()

    def consumed(self) -> Int:
        """Return the absolute next input byte in O(1)."""
        return self._lines.consumed()

    def buffered(self) -> Int:
        """Return retained bytes of the unfinished record in O(1), at most limit.
        """
        return len(self._pending)

    def moments(self) -> Tuple[RunningStats, RunningStats]:
        """Copy the two summaries in O(1). Both counts begin at zero."""
        return (self._x.copy(), self._y.copy())

    def reset(mut self):
        """Reopen empty at byte zero, dropping readings and incomplete data.

        Retain buffer capacity. O(1+buffered()) worst-case work.
        """
        self._lines.reset()
        self._pending.clear()
        self._start = 0
        self._closed = False
        self._x.reset()
        self._y.reset()

    def _append(mut self, more: ImmSpan[UInt8, _]):
        var take = min(len(more), self._limit - len(self._pending))
        self._pending.extend(more[:take])

    def _parse(mut self, length: Int, next: Int) -> TelemetryEvent:
        var start = self._start
        var at = start
        if length > self._limit:
            return TelemetryEvent(
                TelemetryStatus.too_long, start, next, start + self._limit, 0, 0
            )
        var stop = length
        if next - start > length and stop and self._pending[stop - 1] == 13:
            stop -= 1
        var line = self._pending[:stop]
        var x: Float64
        var y: Float64
        var second: Int
        try:
            var (a, n) = _reading(line)
            if n == stop or line[n] != 44:
                return TelemetryEvent(
                    TelemetryStatus.expected_comma, start, next, start + n, 0, 0
                )
            second = n + 1
            at = start + second
            var (b, m) = _reading(line[second:])
            if m != stop - second:
                return TelemetryEvent(
                    TelemetryStatus.trailing_data, start, next, at + m, 0, 0
                )
            x = a
            y = b
        except status:
            return TelemetryEvent(status, start, next, at, 0, 0)
        var left = self._x.copy()
        var right = self._y.copy()
        at = start
        try:
            left.update(x)
            at = start + second
            right.update(y)
        except:
            return TelemetryEvent(
                TelemetryStatus.moment_failure, start, next, at, 0, 0
            )
        self._x = left^
        self._y = right^
        return TelemetryEvent(TelemetryStatus.accepted, start, next, next, x, y)

    def _complete(mut self, length: Int, next: Int) -> TelemetryEvent:
        var result = self._parse(length, next)
        self._pending.clear()
        self._start = next
        return result

    def feed(
        mut self, chunk: ImmSpan[UInt8, _], emit: Some[def(TelemetryEvent)]
    ) raises TelemetryError:
        """Consume n bytes, calling emit for each LF, including blank lines.

        Reject closed streams or Int offset overflow without consumption.
        Empty chunks are otherwise inert. Invalid rows emit a failure and
        leave both moments unchanged. Discard excess bytes through LF.
        Across c calls and N bytes O(c+N) plus callbacks, O(limit+1)
        storage. One call can also parse up to limit buffered bytes.
        """
        if self._closed:
            raise TelemetryError.finished
        if len(chunk) > Int.max - self.consumed():
            raise TelemetryError.offset_overflow
        var i = 0
        while i < len(chunk):
            var base = self.consumed()
            var stop = i + min(4096, len(chunk) - i)
            var hits: List[Int]
            try:
                hits = self._lines.feed(chunk[i:stop])
            except:
                # The whole-chunk check excludes KMP offset overflow.
                raise TelemetryError.offset_overflow
            var cursor = i
            for hit in hits:
                var pos = i + (hit - base)
                self._append(chunk[cursor:pos])
                emit(self._complete(hit - self._start, hit + 1))
                cursor = pos + 1
            self._append(chunk[cursor:stop])
            i = stop

    def finish(mut self, emit: Some[def(TelemetryEvent)]):
        """Close once and emit a nonempty unterminated final record if any.

        A final CR without LF is data. Further finish calls are inert.
        O(1+buffered()) time plus callback, O(1) additional space.
        """
        if not self._closed:
            self._closed = True
            var end = self.consumed()
            if self._start < end:
                emit(self._complete(end - self._start, end))
