from datastructures import SeparableStepper
from std.math import sin


def drift(p: List[Float64], mut dq: List[Float64]):
    dq[0] = p[0]


def kick(q: List[Float64], mut dp: List[Float64]):
    dp[0] = -sin(q[0])


def main() raises:
    var angle: List[Float64] = [1]
    var momentum: List[Float64] = [0]
    var pendulum = SeparableStepper(0, angle, momentum)
    for _ in range(64):
        _ = pendulum.mclachlan(drift, kick, 1.0 / 64)
    print(pendulum.time(), pendulum.position()[0])
