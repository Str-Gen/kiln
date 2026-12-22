from datastructures import RankedMultiMap


def main() raises:
    var scores = RankedMultiMap[Int, String]()
    _ = scores.insert(8, "Kai")
    _ = scores.insert(3, "Jo")
    _ = scores.insert(8, "Sam")
    print(scores.rank(8), scores.select(1).value)
    print(scores.range_count(3, 9))
    print(scores.erase(1).value, scores.select(1).value)
