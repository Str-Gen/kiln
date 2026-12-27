"""Time solver setup and eight signed-grid steps on a linear system."""
from std.benchmark import keep
from datastructures import ExplicitStepper, integrate_n_steps
from timing import header, measure


def _rhs(t: Float64, y: List[Float64], mut dy: List[Float64]):
    for i in range(len(y)):
        dy[i] = 0.5 * t - 0.25 * y[i]


def _run[w: Int](n: Int, label: StringSpan):
    var initial = List[Float64](capacity=n)
    for i in range(n):
        initial.append(Float64((i * 37 + 9) % 113 - 52) / 8)
    var reps = max(2, 8192 // n)
    for m in range(5):

        def run(iteration: Int) {initial, m, n} -> Int:
            try:
                var a = ExplicitStepper[w](0, initial)
                var total = Float64(0)
                var h = Float64(0.0625)
                if m == 0:
                    for _ in range(8):
                        _ = a.rk4(_rhs, h)
                elif m == 1 or m == 2:
                    for _ in range(8):
                        _ = a.modified_midpoint(_rhs, h, 2 if m == 1 else 8)
                elif m == 3:
                    for _ in range(8):
                        _ = a.cash_karp(_rhs, h)
                    total = a.estimate()[n - 1]
                else:

                    def observe(
                        t: Float64, v: List[Float64]
                    ) raises {mut total, n}:
                        total += v[n - 1]

                    _ = integrate_n_steps(a, _rhs, observe, h, 8)
                keep(a)
                return Int((total + a.state()[n - 1]) * 1e7)
            except:
                return -999999999

        var modes: List[String] = ["rk4", "mid2", "mid8", "cash", "grid"]
        measure(modes[m], n, label, reps, run)


def main():
    header()
    for n in [3, 17, 65, 257, 1027]:
        _run[1](n, "1")
        _run[2](n, "2")
        _run[4](n, "4")
        _run[8](n, "8")
        _run[16](n, "16")
