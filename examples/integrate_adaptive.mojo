from datastructures import Dopri5, integrate_adaptive


def decay(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = -y[0]


def show(t: Float64, y: List[Float64]) raises:
    print(t, y[0])


def main() raises:
    var y: List[Float64] = [1]
    var solver = Dopri5(0, y)
    var result = integrate_adaptive(solver, decay, show, 1, 0.5)
    print(result.status, result.accepted, result.rejected)
