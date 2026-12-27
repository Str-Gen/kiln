from datastructures import ExplicitStepper


def spring(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = y[1]
    dy[1] = -y[0]


def main() raises:
    var initial: List[Float64] = [1, 0]
    var solver = ExplicitStepper[2](0, initial)
    var calls = solver.modified_midpoint(spring, 0.25, 8)
    print(solver.state()[0], solver.state()[1], calls)
