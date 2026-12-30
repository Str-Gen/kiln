"""Rosenbrock construction, repeated solves, feedback and sampling."""

from std.benchmark import keep
from std.os import abort
from datastructures import StiffStepper, RosenbrockDenseStep, StepStatus
from timing import header, measure


def _rate(i: Int) -> Float64:
    return -1000.0 if i == 0 else -0.5 * Float64(1 + i % 7)


def _system(t: Float64, x: List[Float64], mut dx: List[Float64]):
    for i in range(len(x)):
        dx[i] = _rate(i) * x[i] + (x[i + 1] / 8 if i + 1 < len(x) else 0)


def _jac(
    t: Float64, x: List[Float64], mut j: List[Float64], mut ft: List[Float64]
):
    for k in range(len(j)):
        j[k] = 0
    for i in range(len(x)):
        j[i * len(x) + i] = _rate(i)
        if i + 1 < len(x):
            j[i * len(x) + i + 1] = 0.125
        ft[i] = 0


def _observe(x: Float64) -> Int:
    return Int(x * 128 + 0.172)


def _coupling[full: Bool](i: Int, j: Int) -> Float64:
    if i == j:
        return _rate(i)
    comptime if full:
        return Float64(((31 * i + 5) * (23 * j + 7)) % 59 - 29) / 128
    else:
        return 0.125 if abs(i - j) == 1 else Float64(0)


def _coupled[
    w: Int, full: Bool
](x: List[Float64], tag: StringSpan, steps: Int) raises:
    var n = len(x)

    def system(t: Float64, y: List[Float64], mut dy: List[Float64]):
        for i in range(len(y)):
            var total = Float64(0)
            comptime if full:
                for k in range(len(y)):
                    total = _coupling[full](i, k) * y[k] + total
            else:
                for k in range(max(0, i - 1), min(len(y), i + 2)):
                    total = _coupling[full](i, k) * y[k] + total
            dy[i] = total

    def jac(
        t: Float64,
        y: List[Float64],
        mut j: List[Float64],
        mut ft: List[Float64],
    ):
        for i in range(len(y)):
            for k in range(len(y)):
                j[i * len(y) + k] = _coupling[full](i, k)
            ft[i] = 0

    var a = StiffStepper[w](0, x)

    def trial(i: Int) {mut a, n} -> Int:
        try:
            _ = a.rosenbrock_trial(system, jac, 0.03125)
            keep(a)
            return _observe(a.trial_state()[i % n])
        except:
            abort("coupled trial")

    comptime name = "dense" if full else "tridiagonal"
    measure(name, n, tag, steps, trial)


def _run[w: Int](n: Int) raises:
    var x = List[Float64](capacity=n)
    for i in range(n):
        x.append(Float64(1 + (37 * i) % 113) / 16)
    var tag = String("w", w)
    var steps = min(1024, 1 + 32768 // (n * n))
    var passes = 16384 // n

    def build(i: Int) {imm x} -> Int:
        try:
            var a = StiffStepper[w](0, x)
            keep(a)
            return len(a)
        except:
            abort("construction")

    measure("build", n, tag, steps, build)
    var solver = StiffStepper[w](0, x)

    def trial(i: Int) {mut solver, n} -> Int:
        try:
            _ = solver.rosenbrock_trial(_system, _jac, 0.03125)
            keep(solver)
            return _observe(solver.trial_state()[i % n])
        except:
            abort("trial")

    measure("trial", n, tag, steps, trial)

    def rms(i: Int) {imm solver} -> Int:
        try:
            keep(solver)
            return _observe(solver.rms_error(1e-5, 1e-4))
        except:
            abort("RMS")

    measure("rms", n, tag, passes, rms)

    def snapshot(i: Int) {imm solver} -> Int:
        try:
            var p = RosenbrockDenseStep(solver)
            keep(p)
            return len(p)
        except:
            abort("snapshot")

    measure("snapshot", n, tag, passes, snapshot)

    var interval = RosenbrockDenseStep(solver)

    def sample(i: Int) {imm interval, n} -> Int:
        try:
            var y = interval.value[w](Float64(1 + i % 31) / 1024)
            keep(y)
            return _observe(y[i % n])
        except:
            abort("sample")

    measure("sample", n, tag, passes, sample)

    def slope(i: Int) {imm interval, n} -> Int:
        try:
            var y = interval.derivative[w](Float64(1 + i % 31) / 1024)
            keep(y)
            return _observe(y[i % n])
        except:
            abort("slope")

    measure("slope", n, tag, passes, slope)

    def reject(i: Int) {mut solver} -> Int:
        try:
            var r = solver.controlled_step(
                _system, _jac, 0.03125, max_retries=0
            )
            if r.status != StepStatus.exhausted:
                abort("expected rejection")
            keep(solver)
            return _observe(r.next_step) + r.evaluations
        except:
            abort("reject")

    measure("reject", n, tag, steps, reject)

    var sequence = StiffStepper[w](0, x)

    def advance(i: Int) {mut sequence, n} -> Int:
        try:
            var r = sequence.controlled_step(
                _system, _jac, Float64(1) / 65536, max_retries=0
            )
            if r.status != StepStatus.accepted:
                abort("expected acceptance")
            keep(sequence)
            return _observe(sequence.state()[i % n]) + r.evaluations
        except:
            abort("advance")

    measure("advance", n, tag, steps, advance)
    _coupled[w, False](x, tag, steps)
    _coupled[w, True](x, tag, steps)


def main() raises:
    header()
    for n in [3, 17, 65]:
        comptime for w in [1, 4, 8, 16]:
            _run[w](n)
