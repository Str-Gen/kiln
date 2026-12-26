"""Shared setup and consumption for nonuniform Hermite interpolation."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import CubicHermite, InterpolationError, pchip, makima
from datastructures.higher_hermite import HermiteSpline


struct _Samples(Movable):
    var x: List[Float64]
    var y: List[Float64]
    var dy: List[Float64]
    var d2y: List[Float64]
    var d3y: List[Float64]
    var ordered: List[Float64]
    var mixed: List[Float64]

    def __init__(out self, n: Int):
        self.x = []
        self.y = []
        self.dy = []
        self.d2y = []
        self.d3y = []
        self.ordered = []
        self.mixed = []
        var t = Float64(-3)
        for i in range(n):
            self.x.append(t)
            self.y.append(Float64((i * 179 + 54) % 101 - 50) / 16)
            self.dy.append(Float64((i * 179 + 125) % 101 - 50) / 16)
            self.d2y.append(Float64((i * 179 + 196) % 101 - 50) / 16)
            self.d3y.append(Float64((i * 179 + 267) % 101 - 50) / 16)
            if i:
                for j in [1, 3, 5, 7]:
                    self.ordered.append(
                        self.x[i - 1] + Float64(j) * (t - self.x[i - 1]) / 8
                    )
            t += Float64(2 + (i * 37 + 3) % 9) / 8
        self.ordered.append(self.x[n - 1])
        for i in range(len(self.ordered)):
            self.mixed.append(self.ordered[(32 * i) % len(self.ordered)])


def _time(
    n: Int,
    mode: Int,
    width: Int,
    sample: Int,
    work: Int,
    operation: Some[def() raises InterpolationError -> Float64],
) raises InterpolationError:
    var reps = max(2, 8192 // work)
    var checksum = Float64(0)
    var start = perf_counter_ns()
    for _ in range(reps):
        var value = operation()
        keep(value)
        checksum += value
    keep(checksum)
    var elapsed = perf_counter_ns() - start
    if sample >= 0:
        var count = reps * (work if mode else 1)
        print(
            n,
            mode,
            width,
            sample,
            Float64(elapsed) / Float64(count),
            checksum,
            count,
            sep=",",
        )


def _sum(data: List[Float64]) -> Float64:
    keep(data)
    var s = Float64(0)
    for y in data:
        s += y
    return s


def _scalar(
    n: Int,
    mode: Int,
    sample: Int,
    x: ImmSpan[Float64, _],
    f: Some[def(Float64) raises InterpolationError -> Float64],
) raises InterpolationError:
    def evaluate() raises InterpolationError {x, f} -> Float64:
        var total = Float64(0)
        for q in black_box(x):
            total += f(q)
        return total

    _time(n, mode, 0, sample, len(x), evaluate)


def run_cubic[modified: Bool]() raises:
    """Compare slope construction, mixed scalar lookups and sorted batches."""
    print("n,mode,width,sample,ns,checksum,work")
    for n in [7, 257, 4099]:
        var s = _Samples(n)
        var curve: CubicHermite
        comptime if modified:
            curve = makima(s.x, s.y)
        else:
            curve = pchip(s.x, s.y)
        for sample in range(-2, 7):
            comptime for w in [1, 2, 4, 8]:

                def build() raises InterpolationError {s, n} -> Float64:
                    var c: CubicHermite
                    comptime if modified:
                        c = makima[w](s.x, s.y)
                    else:
                        c = pchip[w](s.x, s.y)
                    keep(c)
                    return Float64(n) + c.value(s.x[0]) + c.derivative(s.x[0])

                _time(n, 0, w, sample, n, build)

            def one(q: Float64) raises InterpolationError {curve} -> Float64:
                return curve.value(q)

            def slope(q: Float64) raises InterpolationError {curve} -> Float64:
                return curve.derivative(q)

            _scalar(n, 1, sample, s.mixed, one)
            _scalar(n, 2, sample, s.mixed, slope)

            def values() raises InterpolationError {s, curve} -> Float64:
                return _sum(curve.values_sorted(s.ordered))

            def slopes() raises InterpolationError {s, curve} -> Float64:
                return _sum(curve.derivatives_sorted(s.ordered))

            _time(n, 3, 1, sample, len(s.ordered), values)
            _time(n, 4, 1, sample, len(s.ordered), slopes)


def _higher[
    order: Int
](s: _Samples) raises InterpolationError -> HermiteSpline[order]:
    comptime if order == 2:
        return rebind_var[HermiteSpline[order]](
            HermiteSpline[2](s.x, s.y, s.dy, s.d2y)
        )
    else:
        return rebind_var[HermiteSpline[order]](
            HermiteSpline[3](s.x, s.y, s.dy, s.d2y, s.d3y)
        )


def run_higher[order: Int]() raises:
    """Separate point queries from sorted and arbitrary SIMD query batches."""
    print("n,mode,width,sample,ns,checksum,work")
    for n in [7, 257, 4099]:
        var s = _Samples(n)
        var curve = _higher[order](s)
        for sample in range(-2, 7):

            def build() raises InterpolationError {s, n} -> Float64:
                var c = _higher[order](s)
                keep(c)
                return Float64(n) + c.value(s.x[0]) + c.derivative(s.x[0])

            _time(n, 0, 0, sample, n, build)

            def one(q: Float64) raises InterpolationError {curve} -> Float64:
                return curve.value(q)

            def slope(q: Float64) raises InterpolationError {curve} -> Float64:
                return curve.derivative(q)

            _scalar(n, 1, sample, s.mixed, one)
            _scalar(n, 2, sample, s.mixed, slope)

            comptime for w in [1, 2, 4, 8]:
                comptime for mode in range(3, 7):

                    def group() raises InterpolationError {s, curve} -> Float64:
                        comptime if mode == 3:
                            return _sum(curve.values_sorted[w](s.ordered))
                        elif mode == 4:
                            return _sum(
                                curve.derivatives_sorted[1, w](s.ordered)
                            )
                        elif mode == 5:
                            return _sum(curve.values[w](s.mixed))
                        else:
                            return _sum(curve.derivatives[1, w](s.mixed))

                    _time(n, mode, w, sample, len(s.ordered), group)
