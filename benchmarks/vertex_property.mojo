"""Checked gather from prebuilt dense and sparse vertex maps."""

from std.benchmark import black_box, keep
from datastructures import (
    DenseVertexMap,
    SparseVertexMap,
    gather_vertex_properties,
)
from layout_inputs import property_value, requests
from value_timing import header, measure


def _score(values: List[Int]) -> UInt64:
    keep(values)
    var n = len(values)
    return UInt64(10000 + values[0] + 3 * values[n // 2] + 11 * values[n - 1])


def run(n: Int) raises:
    var ids = requests(n)
    var dense = DenseVertexMap[Int](n, fill=0)
    for i in range(n):
        dense.put(i, property_value(i))
    for sample in range(-2, 7):
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 << j

                    def read_dense() raises {dense, ids} -> UInt64:
                        return _score(
                            gather_vertex_properties[w](
                                black_box(dense), black_box(ids)
                            )
                        )

                    measure(0, n, w, sample, read_dense)
    for sample in range(-2, 7):
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 if j == 0 else 4 << j
                    var sparse = SparseVertexMap[Int, w](n)
                    sparse.reserve(n)
                    for i in range(n):
                        sparse.put(i, property_value(i))

                    def read_sparse() raises {sparse, ids} -> UInt64:
                        return _score(
                            gather_vertex_properties(
                                black_box(sparse), black_box(ids)
                            )
                        )

                    measure(1, n, w, sample, read_sparse)


def run_grouped[p: Int](n: Int, mode: Int) raises:
    var ids = requests(n)
    var sparse = SparseVertexMap[Int, p](n)
    sparse.reserve(n)
    for i in range(n):
        sparse.put(i, property_value(i))
    for sample in range(-2, 7):
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 << j

                    def read() raises {sparse, ids} -> UInt64:
                        return _score(
                            gather_vertex_properties[w](
                                black_box(sparse), black_box(ids)
                            )
                        )

                    measure(mode, n, w, sample, read)


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        run(n)
        run_grouped[1](n, 2)
        run_grouped[16](n, 3)
