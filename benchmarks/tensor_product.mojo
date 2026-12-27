"""Time dense output creation for tensor products and ordered reductions."""

from std.benchmark import keep
from datastructures import (
    MultiArray,
    tensor_outer,
    tensor_times_vector,
    tensor_times_matrix,
    tensor_contract,
)
from timing import header, measure


def _fill[r: Int](mut a: MultiArray[Float64, r], factor: Int):
    for i in range(len(a)):
        a.storage()[i] = Float64((factor * i + 19) % 97 - 45) / 8


def _run[w: Int](n: Int, label: StringSpan) raises:
    var a = MultiArray[Float64, 3]([3, n, n], fill=0)
    var b = MultiArray[Float64, 3]([n, 3, n], fill=0)
    var x = MultiArray[Float64, 2]([n + 1, n], fill=0)
    var y = MultiArray[Float64, 2]([3, n], fill=0)
    _fill(a, 107)
    _fill(b, 179)
    _fill(x, 241)
    _fill(y, 151)
    var v = x.storage()[:n]
    var matrix = x.view().matrix()
    var reps = max(1, 4096 // n // n // n)

    def outer(iteration: Int) {x, y} -> Int:
        try:
            var result = tensor_outer[w](y.view(), x.view())
            keep(result)
            return Int(result.storage()[len(result) - 1] * 64)
        except:
            return -99999999

    def middle(iteration: Int) {a, v} -> Int:
        try:
            var result = tensor_times_vector[w](a.view(), 1, v)
            keep(result)
            return Int(result.storage()[len(result) - 1] * 64)
        except:
            return -99999999

    def last(iteration: Int) {a, v} -> Int:
        try:
            var result = tensor_times_vector[w](a.view(), 2, v)
            keep(result)
            return Int(result.storage()[len(result) - 1] * 64)
        except:
            return -99999999

    def transform(iteration: Int) {a, matrix} -> Int:
        try:
            var result = tensor_times_matrix[w](a.view(), 1, matrix)
            keep(result)
            return Int(result.storage()[len(result) - 1] * 64)
        except:
            return -99999999

    def pair(iteration: Int) {a, b} -> Int:
        try:
            var result = tensor_contract[w](a.view(), b.view(), [2, 0], [0, 1])
            keep(result)
            return Int(result.storage()[len(result) - 1] * 64)
        except:
            return -99999999

    measure("outer", n, label, reps, outer)
    measure("middle", n, label, max(2, 4096 // n // n), middle)
    measure("last", n, label, max(2, 4096 // n // n), last)
    measure("matrix", n, label, reps, transform)
    measure("pair", n, label, reps, pair)


def main() raises:
    header()
    for n in [3, 9, 17, 33, 65]:
        _run[1](n, "1")
        _run[2](n, "2")
        _run[4](n, "4")
        _run[8](n, "8")
        _run[16](n, "16")
