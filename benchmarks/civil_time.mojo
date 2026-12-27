"""Checked period conversion, civil arithmetic and ISO text on varying rows."""
from std.benchmark import keep
from datastructures import (
    TickDuration,
    RoundEven,
    CivilTimestamp,
    GregorianDate,
    TimeOfDay,
)
from value_timing import header, measure


def _run(n: Int) raises:
    var stamps = List[CivilTimestamp](capacity=n)
    var texts = List[String](capacity=n)
    var delta = List[Int](capacity=n)
    var seed = UInt64(20261227)
    for i in range(n):
        seed = seed * UInt64(6364136223846793005) + UInt64(1442695040888963407)
        var date = GregorianDate(1800 + i % 600, 1 + i % 12, 1 + i % 28)
        var time = TimeOfDay(microseconds=Int(seed % UInt64(86400000000)))
        var t = CivilTimestamp(date, time)
        stamps.append(t)
        texts.append(t.isoformat())
        delta.append(Int((seed >> 19) % UInt64(2000001)) - 1000000)

    def convert() raises {delta} -> UInt64:
        var sum = UInt64(0)
        for k in delta:
            var x = TickDuration[1001, 30000](k)
            sum += UInt64(x.convert[1, 1000000, RoundEven]().count())
        return sum

    def shifted() raises {stamps, delta} -> UInt64:
        var sum = UInt64(0)
        for i in range(len(stamps)):
            var (days, t) = stamps[i].time().shift(delta[i] * 1000000)
            sum += UInt64(days + 32 + t.microseconds())
        return sum

    def epochs() raises {stamps, delta} -> UInt64:
        var sum = UInt64(0)
        for i in range(len(stamps)):
            var updated = stamps[i].shift(delta[i] * 1000000)
            sum += UInt64(updated.epoch_microseconds())
        return sum

    def read() raises {texts} -> UInt64:
        var sum = UInt64(0)
        for s in texts:
            sum += UInt64(CivilTimestamp(s).epoch_microseconds())
        return sum

    def write() raises {stamps} -> UInt64:
        var sum = UInt64(0)
        for t in stamps:
            var text = t.isoformat()
            keep(text)
            var bytes = text.as_bytes()
            sum += UInt64(len(bytes)) + UInt64(bytes[len(bytes) - 1])
        return sum

    for j in range(-2, 7):
        measure(0, n, 1, j, convert)
        measure(1, n, 1, j, shifted)
        measure(2, n, 1, j, epochs)
        measure(3, n, 1, j, read)
        measure(4, n, 1, j, write)


def main() raises:
    header()
    for n in [7, 257, 4099]:
        _run(n)
