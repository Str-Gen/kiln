# Bounded calendar arithmetic

Use [GregorianDate](../src/datastructures/calendar.mojo) through
`pixi run example-calendar`. Run the [native checks](../tests/test_calendar.mojo)
with `pixi run test-calendar`. The pinned `std.time` supplies clocks
and timing utilities. See [durations and civil timestamps](civil-time.md)
for time-of-day arithmetic and exact period conversion. All results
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

## C27 · Signed month shifts

`date.shift_months(delta)` returns a new date. Keep the day if possible,
otherwise clip to the last day of the destination month. With
`preserve_end=True`, every last day maps to the destination's last
day, even if the month grows. Zero returns the same date under either
policy. A direct shift applies the policy only once. January 31, 2023
plus two months gives March 31. Two successive one-month clips give
February 28 followed by March 28. Thus shifts need not compose or be
invertible, and a clipped date stores no history.

Number the months from 0 to 119,987. At position i check delta against
−i and 119987−i before addition. This avoids overflow at both Int
limits, including negation of the minimum. The quotient and remainder
on division by 12 uniquely recover the destination year and month.
The day rule then yields a valid day, and failure leaves the source
unchanged.

Advance a reference year and month one step at a time, retaining the
original day until arrival. Compare every date in 1600…1999 with 11
deltas and both policies. Separately repeat 4,800 one-month steps for
each direction, policy and January 1800 starting day 28…31. Test exact
bounds, leap centuries and extreme deltas.

The [C27 comparison](references.md#c27--month-shifts) uses prebuilt
dates and deltas. Consume the same date key as for C25. Only preserved
ends have matching Boost semantics.

| Distribution | Intel | AMD |
|---|---:|---:|
| Preserve mixed | 9.56 (0.14) / 22.3 (0.10) | 8.55 (0.019) / 21.2 (0.16) |
| Preserve ends | 8.88 (0.035) / 22.4 (0.14) | 8.50 (0.007) / 21.1 (0.16) |
| Clip mixed, native only | 8.27 (0.009) | 8.11 (0.007) |
| Clip ends, native only | 9.14 (0.011) | 8.04 (0.005) |

The native date stores fields directly, which favors this workload.
No performance comparison is made across different policies.

## C28 · Exact-width calendar text

`GregorianDate(text)` requires exactly ten bytes in ASCII
`YYYY-MM-DD` form. Check length before reading any byte. Check grammar
left to right before field ranges, reporting zero-based byte offsets.
Then apply the C25 constructor. Empty input, year zero, signs, spaces,
time and zone suffixes are errors. No reference to the source survives.

`String(date)` and `writer.write(date)` emit exactly the ten bytes.
Four year digits and two each for month and day suffice by the field
bounds. Successive remainder and quotient operations write each digit
in its fixed position. The initialized buffer contains only digits
and hyphens, so it is valid UTF-8 before conversion to a temporary
string span. The writer consumes this span during the call. Output
growth belongs to the destination.

For years 1…400 check day 0…32 of every month against the independent
table. Use padded standard integer strings and compare parsed fields
against stdlib splitting and `atol`. Exercise all invalid ASCII
substitutions at every byte, a ten-byte input containing a multibyte
character, competing errors, both endpoints and appending into an
existing writer.

Use [C25 mixed inputs](references.md#c28--fixed-calendar-text) and
the calendar measurement method. Time parsing precomputed strings
and formatting precomputed dates separately. Sum the date key after
parsing and the final digit byte of each formatted field.

| Operation | Intel | AMD |
|---|---:|---:|
| Parse | 11.1 (0.042) / 126 (1.6) | 10.3 (0.013) / 114 (0.15) |
| Format | 10.3 (0.005) / 98.3 (0.29) | 8.60 (0.007) / 120 (0.27) |

The fixed layout was faster on this valid subset. The Boost parser
also understands other layouts. Its broader semantics limit what
these figures establish about parsing in general.
