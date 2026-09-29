from datastructures import OrderedMap, OrderedMultiSet


def main() raises:
    var scores = OrderedMap[String, Int]()
    _ = scores.insert_or_assign("pear", 3)
    _ = scores.insert_or_assign("apple", 7)
    _ = scores.insert_or_assign("pear", 9)
    for entry in scores.entries():
        print(entry.key, entry.value)
    print("pear:", scores["pear"])
    var pending = OrderedMultiSet[Int]()
    for priority in [3, 1, 3, 2]:
        pending.insert(priority)
    print("threes:", pending.count(3))
    _ = pending.remove_one(3)
    for value in pending.values():
        print(value)
