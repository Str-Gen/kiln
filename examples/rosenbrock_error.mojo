"""Compare RMS and maximum error control on a stiff trial."""

from datastructures import StiffStepper


def system(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = -40 * y[0] + t
    dy[1] = -y[1]


def derivatives(
    t: Float64, y: List[Float64], mut j: List[Float64], mut ft: List[Float64]
):
    j[0] = -40
    j[1] = 0
    j[2] = 0
    j[3] = -1
    ft[0] = 1
    ft[1] = 0


def main() raises:
    var initial: List[Float64] = [1, 1]
    var solver = StiffStepper(0, initial)
    _ = solver.rosenbrock_trial(system, derivatives, 0.01)
    print(solver.scaled_errors(1e-7, 1e-5))
    print("RMS", solver.rms_error(1e-7, 1e-5))
    print("maximum", solver.error_ratio(1e-7, 1e-5))
    solver.discard()
