"""Count distinct names in several overlapping parts of a log."""
from datastructures import offline_distinct


def main() raises:
    var names: List[String] = ["Ada", "Eli", "Ada", "Bea", "Eli", "Eli"]
    var requests: List[Tuple[Int, Int]] = [
        (3, 6),
        (0, 3),
        (0, 6),
        (2, 2),
        (4, 6),
    ]
    var batch = offline_distinct(names, requests)
    print("counts in request order", batch.counts)
    print("positions added and removed", batch.insertions, batch.removals)
