from datastructures import StiffStepper


def system(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = -40 * y[0] + t


def jacobian(
    t: Float64,
    y: List[Float64],
    mut matrix: List[Float64],
    mut partial_t: List[Float64],
):
    matrix[0] = -40
    partial_t[0] = 1


def main() raises:
    var initial: List[Float64] = [1]
    var solver = StiffStepper(0, initial)
    _ = solver.rosenbrock4(system, jacobian, 0.001)
    print(solver.state()[0], solver.error_ratio(1e-8, 1e-6))
