"""Time one-thread producer and consumer rounds including wraparound."""
from datastructures import spsc_queue, spsc_value, BoundedCounter
from value_timing import header, measure


def _run(n: Int) raises:
    var input = List[UInt64](capacity=n)
    var s = UInt64(20261227)
    for _ in range(n):
        s = s * 6364136223846793005 + 1442695040888963407
        input.append(s >> 33)
    var tx, rx = spsc_queue[UInt64](63)
    var buffer = List[UInt64](length=37, fill=0)

    def single() raises {input, mut tx, mut rx, n} -> UInt64:
        var sum = UInt64(0)
        var at = 0
        while at < n:
            var count = min(n - at, 37)
            for i in range(count):
                _ = tx.push(input[at + i])
            for _ in range(count):
                sum += rx.pop().or_else(0)
            at += count
        return sum

    def batch() raises {input, mut tx, mut rx, n, mut buffer} -> UInt64:
        var sum = UInt64(0)
        var at = 0
        while at < n:
            var count = min(n - at, 37)
            if tx.push_many(input[at : at + count]) != count:
                return UInt64.max
            if rx.pop_many(buffer) != count:
                return UInt64.max
            for i in range(count):
                sum += buffer[i]
            at += count
        return sum

    var writer, reader = spsc_value[UInt64]()

    def latest() raises {input, mut writer, mut reader, n} -> UInt64:
        var sum = UInt64(0)
        for i in range(n):
            writer.publish(input[i])
            if i % 3 == 2:
                sum += reader.take().or_else(0)
        return sum + reader.take().or_else(0)

    def counter() raises {input} -> UInt64:
        var b = BoundedCounter(137)
        var sum = UInt64(0)
        for v in input:
            if v % 3 == 0:
                sum += b.try_reserve(v % 129).or_else(1000)
            elif v % 3 == 1:
                sum += b.fetch_add_saturating(v % 129)
            else:
                sum += UInt64(b.release(v % 129))
        return sum + b.load()

    for j in range(-2, 7):
        measure(0, n, 1, j, single)
        measure(1, n, 1, j, batch)
        measure(2, n, 1, j, latest)
        measure(3, n, 1, j, counter)


def main() raises:
    header()
    for n in [7, 65, 257, 1027, 4099]:
        _run(n)
