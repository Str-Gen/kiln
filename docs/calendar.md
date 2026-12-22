# Bounded calendar arithmetic

Use [GregorianDate](../src/datastructures/calendar.mojo) through
`pixi run example-calendar`. Run the [native checks](../tests/test_calendar.mojo)
with `pixi run test-calendar`. The pinned `std.time` supplies clocks
and durations. No matching calendar conversion was found. All results
are independent values. Operations take O(1) worst-case time and space
on the bounded domain. They neither read a clock nor infer a time zone.
The scalar implementation handles one date at a time with a fixed
number of dependent integer operations and no heap scratch.

## C25 · Days and dates

`GregorianDate(year, month, day)` validates fields in that order before
narrowing the year to UInt16 and month and day to UInt8. The calendar
is proleptic Gregorian from 0001-01-01 to 9999-12-31 without a cutover.
`days_in_month` checks both inputs. Accessors return one-based fields
and equality compares all three. No invalid sentinel is needed.
`serial()` counts days since the first supported date, starting at
zero. `GregorianDate(serial=s)` accepts exactly 0…3,652,058.

For u complete years the number of leap days is ⌊u/4⌋ − ⌊u/100⌋
+ ⌊u/400⌋. Add this to 365u. For January and February add 0 or 31.
For later months first count January and February, then add
⌊(153j+2)/5⌋ for j complete months starting in March. Its successive
differences are 31, 30, 31, 30, 31 twice. Finally add day minus one.

The inverse removes whole 400-year cycles of 146,097 days. The first
three centuries have 36,524 days each. Their last four-year block
is one day short. The fourth century has 36,525 days. Clamp the count
of complete centuries to three so its last day stays in year 400.
Remove blocks of 1,461 days, then at most three single years of 365
days. This leaves a valid zero-based year offset. From March onward
the j above is ⌊(5d+2)/153⌋ for offset d from March 1, obtained by
solving ⌊(153j+2)/5⌋ ≤ d for the largest integer j. All intermediate
products are bounded by a few million after the initial range check.

An independent month table with a 400-year residue test increments a
counter for every valid day, checking both directions for all 3,652,059
dates and 2,424 leap days. Include the 1582 transition, both endpoints,
invalid fields, first invalid days across a cycle and both Int limits.

## Calendar measurements

The [native driver](../benchmarks/calendar.mojo) and [external procedure](references.md#c25--serial-days)
preflight both directions. Exclude input generation and cycle over
n = 1, 257, 16,384 precomputed rows, n max(1, ⌊16384/n⌋) calls per batch.
Use two warmups and seven measurements with [the Horizon protocol](horizon.md#verification-method).
Tables give median ns/call (MAD), native / Boost at n = 16,384 unless
otherwise noted. Forward includes validation and consumes the serial.
Inverse includes field extraction and consumes 512y + 32m + d.

| Operation | Intel | AMD |
|---|---:|---:|
| Forward mixed | 10.4 (0.089) / 8.55 (0.11) | 7.68 (0.29) / 4.24 (0.008) |
| Inverse mixed | 15.1 (0.21) / 12.4 (0.002) | 13.3 (0.18) / 5.89 (0.002) |
| Forward ends | 10.3 (0.047) / 8.27 (0.044) | 7.69 (0.2) / 4.16 (0.004) |
| Inverse ends | 14.8 (0.016) / 12.4 (0.001) | 13.1 (0.16) / 5.84 (0.001) |

Boost was faster in each large case. Its raw day-number constructor
has different checking and representation costs. These timings apply
only to the specified round of field construction or extraction.

## C26 · ISO weeks

`date.iso_week()` returns an `ISOWeekDate` record with week year,
week 1…53 and weekday 1 (Monday) through 7 (Sunday). Constructing a
record directly stores the supplied coordinates without validation.
The operation neither changes the date nor retains any references.

Serial zero is a Monday. The Monday at or before January 4 starts
week one. These starts are strictly increasing and at most three
days from January 1. Compare the day to the starts for this Gregorian
year and the next. At most one adjustment backward or forward is
needed. The number of complete weeks since the selected Monday plus
one is the ISO week. The two endpoints map to 0001-W01-1 and
9999-W52-5. The internal calculation may inspect January 4 of year
10000 without constructing an unsupported date.

An independent enumerator advances weekdays cyclically. The Thursday
of each week determines its ISO year, and the Thursday's ordinal gives
the week number. Compare all 3,652,059 dates and count 71 years of
53 weeks in each full cycle (146097/7 − 400×52). Test fixed transitions
in both directions.

The [week comparison](references.md#c26--iso-weeks) times prebuilt
dates. Consume 512 times the week year plus 8 times the week and the
weekday. Native extraction was faster on the large rows below. The
Boost adapter includes year and weekday conversion.

| Distribution | Intel | AMD |
|---|---:|---:|
| Mixed | 12 (0.11) / 16.4 (0.010) | 9.66 (0.11) / 13.7 (0.024) |
| New Year | 13.3 (0.074) / 21.3 (0.021) | 10.8 (0.23) / 17.8 (0.29) |
