"""Pair workers (left) with eligible jobs (right)."""
from datastructures import BipartiteEdge, hopcroft_karp


def main() raises:
    var workers: List[String] = ["Ada", "Bert", "Cam"]
    var jobs: List[String] = ["Build", "Review", "Deploy"]
    var eligible: List[BipartiteEdge] = [
        BipartiteEdge(0, 0),
        BipartiteEdge(0, 1),
        BipartiteEdge(1, 0),
        BipartiteEdge(2, 1),
        BipartiteEdge(2, 2),
    ]
    var result = hopcroft_karp(len(workers), len(jobs), eligible)
    print("Assignments:", result.cardinality)
    for pair in result.pairs:
        print(workers[pair.left], "->", jobs[pair.right])
    print("All workers assigned:", result.cardinality == len(workers))
    print("Minimum vertex cover:")
    for u in result.cover_left:
        print("worker:", workers[u])
    for v in result.cover_right:
        print("job:", jobs[v])
