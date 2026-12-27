"""Gregorian civil times at microsecond resolution without time zones."""
from std.os import abort
from std.collections import Array, ImmSpan
from .calendar import GregorianDate, CalendarError
from .tick_duration import TickDuration


union TimeError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid calendar fields, overflow or a zero-based byte position."""

    case invalid_hour()
    case invalid_minute()
    case invalid_second()
    case invalid_microsecond()
    case invalid_time()
    case invalid_date(CalendarError)
    case date_overflow()
    case malformed(Int)
    case invalid_precision()


comptime _SECOND = 1000000
comptime _DAY = 86400 * _SECOND
comptime _EPOCH_DAY = 719162


struct TimeOfDay(Comparable, ImplicitlyCopyable, Writable):
    """An owned microsecond in a day of exactly 86,400 seconds.

    The interval is closed at midnight and open at the next midnight.
    All operations use constant time and space.
    """

    var _us: Int

    def __init__(out self):
        """Start at midnight."""
        self._us = 0

    def __init__(
        out self,
        hour: Int,
        minute: Int = 0,
        second: Int = 0,
        microsecond: Int = 0,
    ) raises TimeError:
        """Check hour 0…23, minute and second 0…59, fraction 0…999999."""
        if hour < 0 or hour > 23:
            raise TimeError.invalid_hour()
        if minute < 0 or minute > 59:
            raise TimeError.invalid_minute()
        if second < 0 or second > 59:
            raise TimeError.invalid_second()
        if microsecond < 0 or microsecond >= _SECOND:
            raise TimeError.invalid_microsecond()
        self._us = ((60 * hour + minute) * 60 + second) * _SECOND + microsecond

    def __init__(out self, *, microseconds: Int) raises TimeError:
        """Accept exactly the totals 0…86,399,999,999 since midnight."""
        if microseconds < 0 or microseconds >= _DAY:
            raise TimeError.invalid_time()
        self._us = microseconds

    def microseconds(self) -> Int:
        """Return elapsed microseconds since midnight."""
        return self._us

    def hour(self) -> Int:
        """Return the hour of day, 0…23."""
        return self._us // (_SECOND * 3600)

    def minute(self) -> Int:
        """Return the minute of the hour."""
        return self._us // (_SECOND * 60) % 60

    def second(self) -> Int:
        """Return the second of the minute."""
        return self._us // _SECOND % 60

    def microsecond(self) -> Int:
        """Return the fractional part of the second, 0…999999."""
        return self._us % _SECOND

    def shift(self, microseconds: Int) -> Tuple[Int, Self]:
        """Return signed day carry and a new time for any Int adjustment."""
        var days = microseconds // _DAY
        var result = self
        result._us += microseconds % _DAY
        if result._us >= _DAY:
            days += 1
            result._us -= _DAY
        return days, result

    def __sub__(self, other: Self) -> Int:
        """Return the signed microsecond difference within one day."""
        return self._us - other._us

    def __eq__(self, other: Self) -> Bool:
        """Compare microseconds since midnight."""
        return self._us == other._us

    def __lt__(self, other: Self) -> Bool:
        """Order by microseconds since midnight."""
        return self._us < other._us

    def _format(
        self, mut buf: Array[UInt8, 26], mut i: Int, basic: Bool, digits: Int
    ):
        _put(buf, i, self.hour(), 2)
        if not basic:
            buf[i] = 58
            i += 1
        _put(buf, i, self.minute(), 2)
        if not basic:
            buf[i] = 58
            i += 1
        _put(buf, i, self.second(), 2)
        var us = self.microsecond()
        var places = digits if digits >= 0 else (6 if us else 0)
        if places:
            buf[i] = 46
            i += 1
            _put(buf, i, us, 6)
            i -= 6 - places

    def write_to(self, mut writer: Some[Writer]):
        """Append HH:MM:SS and a six-digit fraction when nonzero."""
        var buf = Array[UInt8, 26](fill=0)
        var i = 0
        self._format(buf, i, False, -1)
        # SAFETY: the initialized prefix only contains ASCII punctuation and digits.
        writer.write(StringSpan(unsafe_from_utf8=Span(buf)[:i]))


def _read(
    data: ImmSpan[UInt8, _], mut pos: Int, n: Int
) raises TimeError -> Int:
    var v = 0
    for _ in range(n):
        if pos == len(data) or data[pos] < 48 or data[pos] > 57:
            raise TimeError.malformed(pos)
        v = 10 * v + Int(data[pos]) - 48
        pos += 1
    return v


def _expect(data: ImmSpan[UInt8, _], mut pos: Int, c: UInt8) raises TimeError:
    if pos == len(data) or data[pos] != c:
        raise TimeError.malformed(pos)
    pos += 1


def _put(mut buf: Array[UInt8, 26], mut pos: Int, var v: Int, n: Int):
    for i in range(n):
        buf[pos + n - 1 - i] = UInt8(48 + v % 10)
        v //= 10
    pos += n


struct CivilTimestamp(Comparable, ImplicitlyCopyable, Writable):
    """An owned Gregorian date and civil time with no clock or zone access.

    Use a shared time convention for comparison and arithmetic. All
    operations use bounded work and constant scratch. Text inputs are
    borrowed only for the call. Text results own their bytes.
    """

    comptime _FIRST = -_EPOCH_DAY * _DAY
    comptime _LAST = (GregorianDate.MAX_SERIAL + 1 - _EPOCH_DAY) * _DAY - 1

    var _us: Int

    def __init__(out self, date: GregorianDate, time: TimeOfDay = TimeOfDay()):
        """Combine two valid components. Time defaults to midnight."""
        self._us = (date.serial() - _EPOCH_DAY) * _DAY + time.microseconds()

    def __init__(out self, *, epoch_microseconds: Int) raises TimeError:
        """Count across 86,400-second days from midnight on 1970-01-01."""
        if epoch_microseconds < Self._FIRST or epoch_microseconds > Self._LAST:
            raise TimeError.date_overflow()
        self._us = epoch_microseconds

    def __init__(out self, text: StringSpan) raises TimeError:
        """Read a basic or extended timestamp, with optional 1…6 decimal places.

        Require ASCII digits, uppercase T, no spaces, zone or leap second.
        Validate grammar before fields. Never retain the input.
        """
        var data = text.as_bytes()
        var i = 0
        var y = _read(data, i, 4)
        var extended = i < len(data) and data[i] == 45
        if extended:
            i += 1
        var m = _read(data, i, 2)
        if extended:
            _expect(data, i, 45)
        var d = _read(data, i, 2)
        _expect(data, i, 84)
        var hour = _read(data, i, 2)
        if extended:
            _expect(data, i, 58)
        var minute = _read(data, i, 2)
        if extended:
            _expect(data, i, 58)
        var second = _read(data, i, 2)
        var us = 0
        if i < len(data):
            _expect(data, i, 46)
            var count = min(6, len(data) - i)
            if count == 0:
                raise TimeError.malformed(i)
            us = _read(data, i, count)
            if i < len(data):
                raise TimeError.malformed(i)
            for _ in range(count, 6):
                us *= 10
        var date: GregorianDate
        try:
            date = GregorianDate(y, m, d)
        except err:
            raise TimeError.invalid_date(err)
        self = Self(date, TimeOfDay(hour, minute, second, us))

    def date(self) -> GregorianDate:
        """Return the independently owned calendar date."""
        try:
            return GregorianDate(serial=self._us // _DAY + _EPOCH_DAY)
        except:
            abort("timestamp outside validated calendar bounds")

    def time(self) -> TimeOfDay:
        """Return the independently owned time of day."""
        try:
            return TimeOfDay(microseconds=self._us % _DAY)
        except:
            abort("invalid remainder for a positive day length")

    def epoch_microseconds(self) -> Int:
        """Return signed civil microseconds relative to 1970-01-01."""
        return self._us

    def shift(self, microseconds: Int) raises TimeError -> Self:
        """Return a new timestamp within years 1…9999 or raise date_overflow."""
        # Differences of supported endpoints fit Int. Check before
        # addition so the caller may supply even Int.min or Int.max.
        if (
            microseconds < Self._FIRST - self._us
            or microseconds > Self._LAST - self._us
        ):
            raise TimeError.date_overflow()
        var result = self
        result._us += microseconds
        return result

    def shift(self, amount: TickDuration[1, 1000000]) raises TimeError -> Self:
        """Shift by an explicit microsecond duration with the same range check.
        """
        return self.shift(amount.count())

    def __sub__(self, other: Self) -> Int:
        """Return signed microseconds, including complete days."""
        return self.epoch_microseconds() - other.epoch_microseconds()

    def __eq__(self, other: Self) -> Bool:
        """Compare both components."""
        return self._us == other._us

    def __lt__(self, other: Self) -> Bool:
        """Order civil values by date, then time of day."""
        return self.epoch_microseconds() < other.epoch_microseconds()

    def _format(self, mut writer: Some[Writer], basic: Bool, digits: Int):
        var buf = Array[UInt8, 26](fill=45)
        var i = 0
        var date = self.date()
        _put(buf, i, date.year(), 4)
        i += Int(not basic)
        _put(buf, i, date.month(), 2)
        i += Int(not basic)
        _put(buf, i, date.day(), 2)
        buf[i] = 84
        i += 1
        self.time()._format(buf, i, basic, digits)
        # SAFETY: all i live bytes are ASCII digits or ISO punctuation.
        writer.write(StringSpan(unsafe_from_utf8=Span(buf)[:i]))

    def isoformat(
        self, *, basic: Bool = False, digits: Int = -1
    ) raises TimeError -> String:
        """Return one of the two ISO layouts, truncating to 0…6 places.

        Use -1 to write six places for a nonzero fraction and omit zero.
        """
        if digits < -1 or digits > 6:
            raise TimeError.invalid_precision()
        var text = String(capacity_bytes=26)
        self._format(text, basic, digits)
        return text^

    def write_to(self, mut writer: Some[Writer]):
        """Append extended ISO text with automatic fractional precision."""
        self._format(writer, False, -1)
