"""Sample state and slope between two integration times."""

from datastructures import StiffStepper, RosenbrockDenseStep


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
    _ = solver.rosenbrock4(system, derivatives, 0.01)
    var interval = RosenbrockDenseStep(solver)
    for k in range(5):
        var t = Float64(k) * interval.end_time() / 4
        print(t, interval.component(t, 0), interval.component_derivative(t, 0))
