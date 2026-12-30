"""Exact solutions and Jacobians shared by stiff integration checks."""

from std.math import exp


def decay(t: Float64, y: List[Float64], mut dy: List[Float64]):
    for i in range(len(y)):
        dy[i] = -Float64(i + 1) * y[i] + t


def jac(
    t: Float64, y: List[Float64], mut j: List[Float64], mut ft: List[Float64]
):
    for i in range(len(y)):
        for k in range(len(y)):
            j[i * len(y) + k] = -Float64(i + 1) if i == k else 0
        ft[i] = 1


def solution(i: Int, y0: Float64, t: Float64) -> Float64:
    var a = 1 / Float64(i + 1)
    return (y0 + a * a) * exp(-t / a) + a * (t - a)


def constant(t: Float64, y: List[Float64], mut dy: List[Float64]):
    for i in range(len(y)):
        dy[i] = 0


def zero_jac(
    t: Float64, y: List[Float64], mut j: List[Float64], mut ft: List[Float64]
):
    for k in range(len(j)):
        j[k] = 0
    for i in range(len(y)):
        ft[i] = 0
