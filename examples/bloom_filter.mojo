from datastructures import BloomFilter


def main() raises:
    var seen = BloomFilter(1024, 4, 42)
    seen.insert(17)
    print(seen.may_contain(17), seen.occupied())
    seen.clear()
    print(seen.may_contain(17))
