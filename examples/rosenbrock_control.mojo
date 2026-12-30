"""Integrate a stiff equation using the returned step proposals."""

from datastructures import StiffStepper, StepStatus


def system(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = -40 * y[0] + t


def derivatives(
    t: Float64, y: List[Float64], mut j: List[Float64], mut ft: List[Float64]
):
    j[0] = -40
    ft[0] = 1


def main() raises:
    var initial: List[Float64] = [1]
    var solver = StiffStepper(0, initial)
    var h = Float64(0.1)
    var calls = 0
    while solver.time() < 0.1:
        var report = solver.controlled_step(
            system, derivatives, min(h, 0.1 - solver.time())
        )
        calls += report.evaluations
        if report.status != StepStatus.accepted:
            print("stopped", report.status)
            break
        h = report.next_step
    print(solver.time(), solver.state()[0], calls)
