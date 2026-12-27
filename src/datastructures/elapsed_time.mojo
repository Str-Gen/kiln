"""Injected wall-clock ticks, decimal elapsed time and writer progress."""


union TimerError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid clock interval, duration, format or progress update."""

    case backwards()
    case overflow()
    case negative_duration()
    case precision()
    case total()
    case increment()


struct WallTimer(Copyable, Movable):
    """Accumulate signed nanosecond timestamp differences into a duration.

    The caller supplies clock readings. Use one monotone time base between
    restarts. Queries preserve the current interval. A failed operation
    leaves the timer unchanged. Constant time and space, independent copies.
    """

    var _at: Int
    var _total: Int
    var _stopped: Bool

    def __init__(out self, now: Int):
        """Start a new running interval with zero accumulated time."""
        self._at = now
        self._total = 0
        self._stopped = False

    def restart(mut self, now: Int):
        """Start from zero, discarding the previous intervals."""
        self = Self(now)

    def is_stopped(self) -> Bool:
        """Return whether the clock is paused."""
        return self._stopped

    def elapsed(self, now: Int) raises TimerError -> Int:
        """Read total nanoseconds. Ignore now while stopped."""
        if self._stopped:
            return self._total
        if now < self._at:
            raise TimerError.backwards()
        var total = Int128(self._total) + Int128(now) - Int128(self._at)
        if total > Int128(Int.max):
            raise TimerError.overflow()
        return Int(total)

    def stop(mut self, now: Int) raises TimerError:
        """Accumulate a running interval once. Repeated stops have no effect."""
        if not self._stopped:
            var total = self.elapsed(now)
            self._total = total
            self._at = now
            self._stopped = True

    def resume(mut self, now: Int) raises TimerError:
        """Exclude the pause since stop. Repeated resumes have no effect."""
        if self._stopped:
            if now < self._at:
                raise TimerError.backwards()
            self._at = now
            self._stopped = False


def format_elapsed(
    nanoseconds: Int, places: Int = 6, pattern: StringSpan = "%w"
) raises TimerError -> String:
    """Replace each %w with exact decimal seconds, rounding ties to even.

    Accept nonnegative durations and zero to nine fractional places.
    Preserve all other bytes. O(1+input+output) time and owned output.
    No clock access or retained storage.
    """
    if nanoseconds < 0:
        raise TimerError.negative_duration()
    if places < 0 or places > 9:
        raise TimerError.precision()
    var unit = 1
    for _ in range(9 - places):
        unit *= 10
    var scaled = nanoseconds // unit
    var twice = (nanoseconds % unit) * 2
    if twice > unit or (twice == unit and scaled % 2 == 1):
        scaled += 1
    var base = 1000000000 // unit
    var amount = String(scaled // base)
    if places:
        amount += "."
        var frac = String(scaled % base)
        for _ in range(places - frac.byte_length()):
            amount += "0"
        amount += frac
    var raw = pattern.as_bytes()
    var outp = String()
    var begin = 0
    var i = 0
    while len(raw) - i >= 2:
        if raw[i] == 37 and raw[i + 1] == 119:
            outp.write(pattern[byte=begin:i], amount)
            i += 2
            begin = i
        else:
            i += 1
    outp.write(pattern[byte=begin:])
    return outp^


def _scale(mut writer: Some[Writer]):
    writer.write("\n0%   10   20   30   40   50   60   70   80   90   100%\n")
    writer.write("|----|----|----|----|----|----|----|----|----|----|\n")


struct ProgressDisplay(Copyable, Movable):
    """Render a scale, 50 integer thresholds and a completion marker.

    Borrow a writer separately per call. Never retain it. Exact counts up
    to Int.max. No change or output on errors. O(1) work and storage per
    call excluding the writer, with at most 52 output bytes per advance.
    """

    var _expected: Int
    var _count: Int
    var _marks: Int

    def __init__(
        out self, total: Int, mut writer: Some[Writer]
    ) raises TimerError:
        """Require a positive expected count and write the scale."""
        if total <= 0:
            raise TimerError.total()
        self._expected = total
        self._count = 0
        self._marks = 0
        _scale(writer)

    def restart(
        mut self, total: Int, mut writer: Some[Writer]
    ) raises TimerError:
        """Reset the count and emit a new scale after checking total."""
        self = Self(total, writer)

    def count(self) -> Int:
        """Return completed units."""
        return self._count

    def expected_count(self) -> Int:
        """Return the current completion target."""
        return self._expected

    def advance(
        mut self, mut writer: Some[Writer], delta: Int = 1
    ) raises TimerError:
        """Report nonnegative progress without passing the target.

        A zero increment emits nothing. Completion emits the final star
        and newline exactly once.
        """
        if delta < 0 or delta > self._expected - self._count:
            raise TimerError.increment()
        if not delta:
            return
        self._count += delta
        var marks = Int((Int128(self._count) * 50) // Int128(self._expected))
        for _ in range(self._marks, marks):
            writer.write("*")
        self._marks = marks
        if self._count == self._expected:
            writer.write("*\n")
