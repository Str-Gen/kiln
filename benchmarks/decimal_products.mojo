"""Full-precision decimal products, division, fused sums and next values."""
from std.benchmark import keep
from std.collections import ImmSpan
from datastructures import Decimal64
from timing import header, measure


def _time[
    op: Int
](
    label: StringSpan,
    x: ImmSpan[Decimal64, _],
    y: ImmSpan[Decimal64, _],
    z: ImmSpan[Decimal64, _],
) raises:
    var zero = Decimal64()

    def run(iteration: Int) {x, y, z, zero} -> Int:
        var total = 0
        try:
            for i in range(len(x)):
                var r: Decimal64
                comptime if op == 0:
                    r = x[i] * y[i]
                elif op == 1:
                    r = x[i] / y[i]
                elif op == 2:
                    r = x[i].fma(y[i], z[i])
                elif op == 3:
                    r = x[i].next_up()
                elif op == 4:
                    r = x[i] / Decimal64(8)
                else:
                    r = x[i].fma(Decimal64(1), z[i])
                keep(r)
                total += Int(r < zero)
        except:
            return -1
        return total

    measure(label, len(x), "native", max(2, 8192 // len(x)), run)


def main() raises:
    header()
    for n in [7, 65, 257, 1027, 4099]:
        var x = List[Decimal64](capacity=n)
        var y = List[Decimal64](capacity=n)
        var z = List[Decimal64](capacity=n)
        for i in range(n):
            var a = 1000000000000000 + (i * 93073 + 101) * 191
            var b = 9999999999999999 - i * 49071
            x.append(Decimal64(a if i % 2 else -a, -15))
            y.append(Decimal64(b, -15))
            z.append(Decimal64(884311 - i, -6))
        _time[0]("product", x, y, z)
        _time[1]("divide", x, y, z)
        _time[2]("fma", x, y, z)
        _time[3]("next", x, y, z)
        _time[4]("divide8", x, y, z)
        _time[5]("fma1", x, y, z)
