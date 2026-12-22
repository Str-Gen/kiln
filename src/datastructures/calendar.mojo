"""Bounded proleptic Gregorian arithmetic. See docs/calendar.md."""


from std.collections import Array


union CalendarError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid calendar fields or serial day outside the supported range."""

    case invalid_year()
    case invalid_month()
    case invalid_day()
    case invalid_serial()
    case month_overflow()
    case invalid_length()
    case invalid_character(Int)


def _leap(year: Int) -> Bool:
    return year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)


def _month_length(year: Int, month: Int) -> Int:
    if month == 2:
        return 28 + Int(_leap(year))
    # Odd months are long through July. The parity flips in August.
    return 30 + ((month + Int(month > 7)) % 2)


def _before_year(year: Int) -> Int:
    var y = year - 1
    return 365 * y + y // 4 - y // 100 + y // 400


def _before_month(year: Int, month: Int) -> Int:
    if month <= 2:
        return 31 * (month - 1)
    # From March the pattern of five months totals 153 days.
    return 59 + Int(_leap(year)) + (153 * (month - 3) + 2) // 5


def _week_one(year: Int) -> Int:
    # January 4 belongs to ISO week one. Serial zero is a Monday.
    var fourth = _before_year(year) + 3
    return fourth - fourth % 7


@fieldwise_init
struct ISOWeekDate(ImplicitlyCopyable):
    """Week coordinates returned by GregorianDate.iso_week().

    Fields are ISO week year, week 1…53 and weekday 1 (Monday) to 7
    (Sunday). Plain result record with unchecked O(1) construction and copy.
    """

    var year: Int
    var week: Int
    var weekday: Int


struct GregorianDate(Equatable, ImplicitlyCopyable, Writable):
    """A date from 0001-01-01 through 9999-12-31, without time or zone.

    Use Gregorian leap rules throughout with no historical cutover.
    All operations and copies take O(1) time and space. Construction
    either validates every field or raises without publishing a value.
    """

    comptime MAX_SERIAL = 3652058
    """Last supported serial, inclusive."""

    var _year: UInt16
    var _month: UInt8
    var _day: UInt8

    @staticmethod
    def days_in_month(year: Int, month: Int) raises CalendarError -> Int:
        """Check year 1…9999 then month 1…12 and return 28…31."""
        if year < 1 or year > 9999:
            raise CalendarError.invalid_year()
        if month < 1 or month > 12:
            raise CalendarError.invalid_month()
        return _month_length(year, month)

    def __init__(
        out self, year: Int, month: Int, day: Int
    ) raises CalendarError:
        """Validate year, month and one-based day in that order."""
        var limit = Self.days_in_month(year, month)
        if day < 1 or day > limit:
            raise CalendarError.invalid_day()
        self._year = UInt16(year)
        self._month = UInt8(month)
        self._day = UInt8(day)

    def __init__(out self, *, serial: Int) raises CalendarError:
        """Invert serial() for a zero-based day in [0, MAX_SERIAL]."""
        if serial < 0 or serial > Self.MAX_SERIAL:
            raise CalendarError.invalid_serial()
        # The last day of a leap block still belongs to that block. Clamp
        # the count of whole centuries and years to the last legal index.
        var cycles = serial // 146097
        var offset = serial % 146097
        var hundreds = min(3, offset // 36524)
        offset -= hundreds * 36524
        var fours = offset // 1461
        offset %= 1461
        var singles = min(3, offset // 365)
        offset -= singles * 365
        var y = 1 + 400 * cycles + 100 * hundreds + 4 * fours + singles
        var march = 59 + Int(_leap(y))
        var m = 1 if offset < 31 else 2
        if offset >= march:
            m = 3 + (5 * (offset - march) + 2) // 153
        self._year = UInt16(y)
        self._month = UInt8(m)
        self._day = UInt8(1 + offset - _before_month(y, m))

    def __init__(out self, text: StringSpan) raises CalendarError:
        """Read exactly YYYY-MM-DD in ASCII, without retaining any bytes.

        Require ten bytes including both hyphens. Check length first, then
        grammar from left to right with zero-based invalid byte offsets,
        then year, month and day. No whitespace, time or zone suffix.
        """
        var input = text.as_bytes()
        if len(input) != 10:
            raise CalendarError.invalid_length()
        var y = 0
        var m = 0
        var d = 0
        for i in range(10):
            var c = input[i]
            if i == 4 or i == 7:
                if c != 45:
                    raise CalendarError.invalid_character(i)
                continue
            if c < 48 or c > 57:
                raise CalendarError.invalid_character(i)
            var value = Int(c) - 48
            if i < 4:
                y = 10 * y + value
            elif i < 7:
                m = 10 * m + value
            else:
                d = 10 * d + value
        self = Self(y, m, d)

    def write_to(self, mut writer: Some[Writer]):
        """Append exactly ten ASCII bytes, including leading zeroes.

        O(1) time and space excluding destination growth. Never mutate the date.
        """
        var digits = Array[UInt8, 10](fill=45)
        var year = self.year()
        for i in range(4):
            digits[3 - i] = UInt8(48 + year % 10)
            year //= 10
        digits[5] = UInt8(48 + self.month() // 10)
        digits[6] = UInt8(48 + self.month() % 10)
        digits[8] = UInt8(48 + self.day() // 10)
        digits[9] = UInt8(48 + self.day() % 10)
        # SAFETY: every byte is an ASCII digit or a hyphen.
        writer.write(StringSpan(unsafe_from_utf8=Span(digits)))

    def year(self) -> Int:
        """Gregorian year, 1…9999."""
        return Int(self._year)

    def month(self) -> Int:
        """Calendar month, 1…12."""
        return Int(self._month)

    def day(self) -> Int:
        """Day of the month, 1…31."""
        return Int(self._day)

    def serial(self) -> Int:
        """Days since 0001-01-01. The first date has serial zero."""
        return (
            _before_year(self.year())
            + _before_month(self.year(), self.month())
            + self.day()
            - 1
        )

    def iso_week(self) -> ISOWeekDate:
        """Return ISO year, week and weekday in O(1) without mutation.

        Week one contains January 4. The ISO year may differ from the
        calendar year near New Year. Both supported endpoints stay within
        years 1…9999.
        """
        var day = self.serial()
        var y = self.year()
        var first = _week_one(y)
        if day < first:
            y -= 1
            first = _week_one(y)
        elif day >= _week_one(y + 1):
            y += 1
            first = _week_one(y)
        return ISOWeekDate(y, 1 + (day - first) // 7, 1 + day % 7)

    def shift_months(
        self, delta: Int, *, preserve_end: Bool = False
    ) raises CalendarError -> Self:
        """Return a direct signed calendar-month shift in O(1).

        Clip the original day to the destination month's length. With
        preserve_end=True a last day always maps to a last day. Each
        call starts from its receiver, so consecutive shifts can differ
        from a single combined shift. A zero delta returns the same
        date. Reject destinations outside years 1…9999 before addition,
        even at either Int extreme. Never mutate the source.
        """
        var index = 12 * (self.year() - 1) + self.month() - 1
        if delta < -index or delta > 9999 * 12 - 1 - index:
            raise CalendarError.month_overflow()
        var dest = index + delta
        var y = 1 + dest // 12
        var m = 1 + dest % 12
        var limit = _month_length(y, m)
        var carry = preserve_end and self.day() == _month_length(
            self.year(), self.month()
        )
        return Self(y, m, limit if carry else min(self.day(), limit))

    def __eq__(self, other: Self) -> Bool:
        """Compare all three fields."""
        return (
            self._year == other._year
            and self._month == other._month
            and self._day == other._day
        )
