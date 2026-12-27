from datastructures import StiffStepper


def decay(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = -1000 * y[0]


def jacobian(t: Float64, y: List[Float64], mut matrix: List[Float64]):
    matrix[0] = -1000


def main() raises:
    var initial: List[Float64] = [11]
    var solver = StiffStepper(0, initial)
    var updates = solver.implicit_euler(decay, jacobian, 0.01)
    print(updates, solver.state()[0])  # one update, value near one
