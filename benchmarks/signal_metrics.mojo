"""Time absolute Gini, Hoyer and reference and blind SNR."""
from std.benchmark import keep
from datastructures import absolute_gini, hoyer_sparsity, CenteredSNR, m2m4_snr
from timing import header, measure


def _case[w: Int](x: List[Float64], y: List[Float64]):
    var reps = max(1, 4096 // len(x))
    var label = String(w)

    def gini(rep: Int) {x} -> Int:
        try:
            var r = absolute_gini[w](x)
            keep(r)
            return Int(r * 1e5)
        except:
            return -999999999

    def hoyer(rep: Int) {x} -> Int:
        try:
            var r = hoyer_sparsity[w](x)
            keep(r)
            return Int(r * 1e5)
        except:
            return -999999999

    def oracle(rep: Int) {x, y} -> Int:
        try:
            var a = CenteredSNR()
            a.update_all[w](x, y)
            var r = a.result().ratio
            keep(r)
            return Int(r * 1e5)
        except:
            return -999999999

    def blind(rep: Int) {x} -> Int:
        try:
            var r = m2m4_snr[w](x).ratio
            keep(r)
            return Int(r * 1e5)
        except:
            return -999999999

    measure("gini", len(x), label, reps, gini)
    measure("hoyer", len(x), label, reps, hoyer)
    measure("oracle", len(x), label, reps, oracle)
    measure("blind", len(x), label, reps, blind)


def main():
    header()
    for n in [13, 65, 257, 1027, 4099]:
        var u = UInt64(20261227)
        var x = List[Float64](capacity=n)
        var y = List[Float64](capacity=n)
        for i in range(n):
            u = u * 6364136223846793005 + 1442695040888963407
            x.append(
                Float64(2 * (i % 4) - 3)
                + Float64(Int((u >> 32) % 33) - 16) / 32
            )
            y.append(x[i] + Float64(Int((u >> 16) % 31) - 15) / 64)
        comptime for w in [1, 2, 4, 8]:
            _case[w](x, y)
