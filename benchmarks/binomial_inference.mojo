"""Time scalar confidence limits and batches of binomial tests."""

from std.benchmark import black_box, keep
from std.os import abort
from datastructures import Alternative, BinomialObservation
from timing import header, measure


def _bounds():
    var counts = List[BinomialObservation]()
    for k in range(132, 196):
        try:
            counts.append(BinomialObservation(1000, k))
        except:
            abort("counts")
    comptime for side in range(3):

        def one(i: Int) {imm counts} -> Int:
            var x = black_box(counts[i & 63])
            try:
                comptime if side == 0:
                    var l = x.lower_bound(0.025)
                    keep(l)
                    return Int(l * 1e8 + 0.5)
                elif side == 1:
                    var u = x.upper_bound(0.025)
                    keep(u)
                    return Int(u * 1e8 + 0.5)
                else:
                    var a, b = x.confidence_interval()
                    keep(a)
                    keep(b)
                    return Int((a + b) * 1e8 + 0.5)
            except:
                abort("bounds")

        comptime label = "lower" if side == 0 else "upper" if side == 1 else "interval"
        measure(label, 1000, "kiln", 64, one)


def _tests(m: Int, n: Int, k: Int, mode: StringSpan, alt: Alternative) raises:
    var obs = BinomialObservation(n, k)
    var s = UInt64(20261230)
    var p = List[Float64](capacity=m + 1)
    p.append(-1)
    for _ in range(m):
        s = s * 6364136223846793005 + 1442695040888963407
        var q = Int(s >> 51)
        p.append(
            Float64(q) / 8388608 if k
            == 0 else 0.25 + Float64(q - 4096) / 131072
        )
    var args = ImmSpan(p)[1:]
    comptime for w in [1, 2, 4, 8]:

        def one(i: Int) {imm obs, imm args, imm alt, imm m} -> Int:
            try:
                var values = obs.p_values[w](args, alt)
                keep(values)
                return Int(
                    (values[0] + values[m // 2] + values[m - 1]) * 1e6 + 0.5
                )
            except:
                abort("probability")

        measure(mode, m, String("w", w), max(1, 1024 // m), one)


def main() raises:
    header()
    _bounds()
    for m in [17, 4099]:
        _tests(m, 64, 17, "small", Alternative.two_sided)
        _tests(m, 4096, 1024, "central", Alternative.two_sided)
        _tests(m, 4096, 1024, "less", Alternative.less)
        _tests(m, 4096, 1024, "greater", Alternative.greater)
        _tests(m, 4096, 0, "boundary", Alternative.two_sided)
