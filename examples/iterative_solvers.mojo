"""Sparse solves with explicit stopping diagnostics."""

from datastructures import (
    gmres,
    CSRMatrix,
    SparseEntry,
    IterationStatus,
    conjugate_gradient,
)


def main() raises:
    var entries = [
        SparseEntry(0, 0, 4),
        SparseEntry(0, 1, -1),
        SparseEntry(1, 0, -1),
        SparseEntry(1, 1, 3),
    ]
    var a = CSRMatrix(2, 2, entries)
    var rhs: List[Float64] = [2, 5]
    var initial: List[Float64] = [0, 0]
    var result = conjugate_gradient(a, rhs, initial, max_iterations=8)
    if result.status == IterationStatus.converged:
        print("CG", result.solution, "steps", result.iterations())
    else:
        print(
            result.status,
            "residual",
            result.residuals[len(result.residuals) - 1],
        )

    # A two-step cycle solves this quarter-turn. A single direction stalls.
    var rotation = [SparseEntry(0, 1, -1), SparseEntry(1, 0, 1)]
    var turn = CSRMatrix(2, 2, rotation)
    var unit: List[Float64] = [1, 0]
    var answer = gmres(turn, unit, initial, restart=2, max_iterations=4)
    print("GMRES", answer.status, answer.solution, answer.residuals)
