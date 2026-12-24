"""Deterministic inputs for exact value and packed mask comparisons."""

from datastructures import Rational, TriBool


def step(x: UInt64) -> UInt64:
    return x * 6364136223846793005 + 1442695040888963407


def components(t: UInt64) -> Tuple[Int64, Int64, Int64, Int64]:
    var a = Int64(t & 65535) - 32768
    var b = Int64((t >> 16) & 8191) + 1
    var c = Int64((t >> 32) & 65535) - 32768
    var d = Int64((t >> 48) & 8191) + 1
    if t & 0x80000000:
        b = -b
    if t >> 63:
        d = -d
    return a, b, c, d


def fractions(t: UInt64) raises -> Tuple[Rational, Rational]:
    var (a, b, c, d) = components(t)
    return Rational(a, b), Rational(c, d)


def state(i: Int) -> TriBool:
    if i == 2:
        return TriBool.unknown
    return TriBool.from_bool(i == 1)


def code(value: TriBool) -> Int:
    return 2 if value == TriBool.unknown else Int(value == TriBool.true_value)


def keys(n: Int, seed: UInt64) -> List[UInt64]:
    var data = List[UInt64](capacity=n)
    var s = seed
    for i in range(n):
        s = step(s)
        data.append(s if i % 7 else UInt64(3))
    return data^
