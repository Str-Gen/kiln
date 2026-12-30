"""Price prepared exact readings, coordinate changes and cancellation."""

from std.benchmark import keep
from std.os import abort
from datastructures import DimensionBase, DimensionSystem, AffineUnit, Rational
from timing import header, measure


struct Frame(DimensionBase):
    comptime symbol: StaticString = "fr"


comptime D = DimensionSystem[Frame].Base[Frame]
comptime A = AffineUnit[D, 3, 2, -7, 3]
comptime B = AffineUnit[D, 5, 9, 45967, 180]
comptime Origin = AffineUnit[D]
comptime Large = AffineUnit[D, Int.max, 1, -Int.max]


def _reading(mut s: UInt64) raises -> Rational:
    s = s * 6364136223846793005 + 1442695040888963407
    return Rational(Int64(s % 2000001) - 1000000, Int64((s >> 32) % 997) + 1)


def _token(x: Rational) -> Int:
    return Int((x.numerator() ^ x.denominator()) & 65535)


def _time[mode: Int](label: StringSpan, a: List[Rational], b: List[Rational]):
    var n = len(a)

    def run(i: Int) {imm a, imm b, n} -> Int:
        keep(a)
        keep(b)
        var checksum = 0
        try:
            for j in range(n):
                var p = A.Point(a[j])
                comptime if mode == 0:
                    checksum += Int(p < A.Point(b[j]))
                elif mode == 1:
                    checksum += _token(p.to(B()).value())
                elif mode == 2:
                    checksum += _token((p - B.Point(b[j])).value())
                elif mode == 3:
                    checksum += _token((p + B.Delta(b[j])).value())
                elif mode == 4:
                    checksum += _token((p - A.Point(b[j])).value())
                else:
                    checksum += _token(Large.Point(a[j]).to(Origin()).value())
        except:
            abort("invalid affine benchmark input")
        return checksum

    measure(label, n, "kiln", max(1, 4096 // n), run)


def main() raises:
    header()
    for n in [17, 4099]:
        var a = List[Rational]()
        var b = List[Rational]()
        var state = UInt64(20261230)
        for _ in range(n):
            a.append(_reading(state))
            b.append(_reading(state))
        _time[0]("order", a, b)
        _time[1]("convert", a, b)
        _time[2]("difference", a, b)
        _time[3]("translate", a, b)
        _time[4]("same", a, b)
    var c = List[Rational]()
    for i in range(129):
        c.append(Rational(Int64(i % 3)))
    _time[5]("cancel", c, c)
