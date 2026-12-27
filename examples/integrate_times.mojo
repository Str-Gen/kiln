from datastructures import Dopri5, integrate_times


def decay(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = -y[0]


def show(t: Float64, y: List[Float64]) raises:
    print(t, y[0])


def main() raises:
    var y: List[Float64] = [1]
    var solver = Dopri5(0, y)
    var times: List[Float64] = [0, 0.01, 0.25, 0.5, 1]
    var result = integrate_times(solver, decay, show, times, 0.5)
    print(result.status, result.accepted, result.rejected)
