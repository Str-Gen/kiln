"""Consume up to 13 results or observe an entire materialized list."""

from std.benchmark import keep
from std.iter import Iterator, StopIteration


def score(a: List[Int]) -> UInt64:
    keep(a)
    var s = 65536 + len(a)
    if a:
        s += a[0] + 3 * a[len(a) // 2] + 11 * a[len(a) - 1]
    return UInt64(s)


def prefix[I: Iterator](mut stream: I) -> UInt64 where I.Element == Int:
    var s = 0
    for i in range(1, 14):
        try:
            s += i * (4096 + rebind_var[Int](next(stream)))
        except StopIteration:
            break
    return UInt64(s)


def materialize[
    I: Iterator
](mut stream: I, capacity: Int) -> UInt64 where I.Element == Int:
    var values = List[Int](capacity=capacity)
    while True:
        try:
            values.append(rebind_var[Int](next(stream)))
        except StopIteration:
            break
    return score(values)
