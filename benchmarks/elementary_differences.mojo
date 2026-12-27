"""Time pointwise power and square-root differences and cardinal hyperbolic sine."""
from std.benchmark import keep
from datastructures import powm1_many, pow1p_many, sqrt1pm1_many, sinhc_many
from timing import header, measure


def _case[
    w: Int
](
    x: List[Float64],
    y: List[Float64],
    q: List[Float64],
    r: List[Float64],
    t: List[Float64],
):
    var reps = max(1, 4096 // len(x))
    var label = String(w)

    def power(rep: Int) {x, y} -> Int:
        try:
            var v = powm1_many[w](x, y)
            keep(v)
            return Int((v[0] + v[len(v) - 1]) * 1e6)
        except:
            return -999999999

    def perturb(rep: Int) {q, y} -> Int:
        try:
            var v = pow1p_many[w](q, y)
            keep(v)
            return Int((v[0] + v[len(v) - 1]) * 1e6)
        except:
            return -999999999

    def root(rep: Int) {r} -> Int:
        try:
            var v = sqrt1pm1_many[w](r)
            keep(v)
            return Int((v[0] + v[len(v) - 1]) * 1e6)
        except:
            return -999999999

    def cardinal(rep: Int) {t} -> Int:
        try:
            var v = sinhc_many[w](t)
            keep(v)
            return Int((v[0] + v[len(v) - 1]) * 1e6)
        except:
            return -999999999

    measure("powm1", len(x), label, reps, power)
    measure("pow1p", len(x), label, reps, perturb)
    measure("sqrt1pm1", len(x), label, reps, root)
    measure("sinhc", len(x), label, reps, cardinal)


def main():
    header()
    for n in [13, 65, 257, 1027, 4099]:
        var u = UInt64(20261227)
        var x = List[Float64](capacity=n)
        var y = List[Float64](capacity=n)
        var q = List[Float64](capacity=n)
        var r = List[Float64](capacity=n)
        var t = List[Float64](capacity=n)
        for i in range(n):
            u = u * 6364136223846793005 + 1442695040888963407
            x.append(1 + Float64(Int((u >> 32) % 127) - 63) / 1024)
            y.append(Float64(Int((u >> 16) % 57) - 28) / 8)
            q.append(x[i] - 1)
            r.append(Float64(Int(u % 255) - 127) / 128)
            t.append(Float64(Int((u >> 41) % 4097) - 2048) / 512)
        comptime for w in [1, 2, 4, 8]:
            _case[w](x, y, q, r, t)
