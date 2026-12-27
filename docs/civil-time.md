# Durations and civil timestamps

Use [`TickDuration`](../examples/tick_duration.mojo) to change units,
[`TimeOfDay`](../examples/time_of_day.mojo) when only the day carry
matters and [`CivilTimestamp`](../examples/civil_timestamp.mojo) when
the date matters too. All three are independent values. Copying
and arithmetic use constant storage. No operation reads a clock.

## Choosing the rounding rule

`TickDuration[1001,30000](3)` means three ticks, each lasting
1001/30000 seconds. Its `convert[1,1000000]()` returns 100100
microseconds. The two positive period parameters are compile-time
`Int` values. Direct comparisons require the same parameters.
`count()` returns the signed tick count.

Use the third conversion parameter for a different rounding policy.

| Rule | −2.5 ticks | −1.5 ticks | +1.5 ticks | +2.5 ticks |
|---|---:|---:|---:|---:|
| `Truncate` (default) | −2 | −1 | 1 | 2 |
| `RoundDown` | −3 | −2 | 1 | 2 |
| `RoundUp` | −2 | −1 | 2 | 3 |
| `RoundEven` | −2 | −2 | 2 | 2 |

A custom `TickRounding.increment` receives the original sign, parity
of the truncated magnitude, exact remainder and denominator. For an
exact result always return false. See the [round away from zero
example](../tests/test_tick_duration.mojo). Conversion uses at most
64 long division steps and rounds once. `DurationError.overflow`
means the rounded result lies outside `Int.min…Int.max`.

## Crossing midnight

`TimeOfDay()` is midnight. Supply hour, minute, second and
microsecond fields or use `microseconds=` for the elapsed time
since midnight. A day has 86,400,000,000 microseconds. The first
tick belongs to the day and the next midnight belongs to the next
day. `shift(-1)` at midnight returns a carry of −1 and
`23:59:59.999999`. Both signs of `Int` are valid even at the limits.
Subtracting times returns the difference on the same day.

`CivilTimestamp` combines a [Gregorian date](calendar.md) with a
time, defaulting to midnight. `epoch_microseconds=` counts from
1970-01-01 at midnight. The inclusive limits are −62,135,596,800,000,000
and 253,402,300,799,999,999. `shift` accepts either an `Int` number
of microseconds or a `TickDuration[1,1000000]`. It returns a new
value or raises `TimeError.date_overflow()`. Subtraction returns
signed microseconds. Use a single convention for both operands.
Every day is the same length. Time zones, daylight saving changes
and leap seconds are outside this model.

## Parsing and formatting

The [text example](../examples/iso_timestamp.mojo) uses the two
supported ISO layouts, `2024-02-29T04:05:06` and `20240229T040506`.
An optional point introduces one to six decimal digits. Use ASCII
digits, uppercase T, no spaces and no suffix. Basic and extended
fields cannot be mixed. The parser borrows the text only during
construction. It checks syntax first. `TimeError.malformed(i)`
gives the zero-based bad byte or the input length when truncated.
A bad date carries a `CalendarError`. Time fields have separate
range errors. Hours run from 0 to 23 and seconds from 0 to 59.

`isoformat()` returns owned extended text. Set `basic=True` to drop
the separators. With `digits=-1` the fraction is absent for whole
seconds and otherwise uses six places. Explicit precision 0…6
truncates the fraction. Other requests raise `invalid_precision()`.
`String(timestamp)` uses the extended default. At most 26 bytes
are read or emitted for a valid timestamp. Formatting to a writer
uses a fixed local buffer. See the [measurements and proof](f-series/review-wave27.md).
