"""Time eight fixed steps including workspaces, excluding input generation."""
from std.benchmark import keep
from datastructures import SeparableStepper, StiffStepper
from timing import header, measure


def _drift(p: List[Float64], mut dq: List[Float64]):
    for i in range(len(p)):
        dq[i] = p[i]


def _kick(q: List[Float64], mut dp: List[Float64]):
    for i in range(len(q)):
        dp[i] = -q[i]


def _system(t: Float64, x: List[Float64], mut dy: List[Float64]):
    for i in range(len(x)):
        dy[i] = -8 * x[i] + (0.5 * x[i + 1] if i + 1 < len(x) else Float64(0))


def _jac(t: Float64, x: List[Float64], mut j: List[Float64]):
    var n = len(x)
    for i in range(n):
        for k in range(n):
            j[i * n + k] = -8 if i == k else (
                Float64(0.5) if i + 1 == k else Float64(0)
            )


def _jac_time(
    t: Float64, x: List[Float64], mut j: List[Float64], mut ft: List[Float64]
):
    _jac(t, x, j)
    for i in range(len(x)):
        ft[i] = 0


def _run[w: Int](n: Int, label: StringSpan, x: List[Float64]):
    def euler(i: Int) {x, n} -> Int:
        try:
            var a = SeparableStepper[w](0, x, x)
            for _ in range(8):
                _ = a.symplectic_euler(_drift, _kick, 0.0625)
            keep(a)
            return Int(a.position()[n - 1] * 1e5)
        except:
            return -999999999

    def fourth(i: Int) {x, n} -> Int:
        try:
            var a = SeparableStepper[w](0, x, x)
            for _ in range(8):
                _ = a.mclachlan(_drift, _kick, 0.0625)
            keep(a)
            return Int(a.position()[n - 1] * 1e5)
        except:
            return -999999999

    def backward(i: Int) {x, n} -> Int:
        try:
            var b = StiffStepper[w](0, x)
            for _ in range(8):
                _ = b.implicit_euler(_system, _jac, 0.0625)
            keep(b)
            return Int(b.state()[n - 1] * 1e5)
        except:
            return -999999999

    def stiff(i: Int) {x, n} -> Int:
        try:
            var b = StiffStepper[w](0, x)
            for _ in range(8):
                _ = b.rosenbrock4(_system, _jac_time, 0.0625)
            keep(b)
            return Int((b.state()[n - 1] + b.estimate()[0]) * 1e5)
        except:
            return -999999999

    measure("symplectic", n, label, max(2, 2048 // n), euler)
    measure("mclachlan", n, label, max(2, 512 // n), fourth)
    if n <= 65:
        measure("implicit", n, label, max(2, 256 // (n * n)), backward)
        measure("rosenbrock", n, label, max(2, 128 // (n * n)), stiff)


def main():
    header()
    for n in [1, 3, 17, 65, 257, 1027]:
        var x = List[Float64](capacity=n)
        for i in range(n):
            x.append(Float64(1 + i % 19) / 16)
        _run[1](n, "1", x)
        _run[2](n, "2", x)
        _run[4](n, "4", x)
        _run[8](n, "8", x)
        _run[16](n, "16", x)
