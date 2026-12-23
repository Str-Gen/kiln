from datastructures import CompositeKey, FlatMap, prefix_window


def main() raises:
    comptime Key = CompositeKey[String, Int]
    var speeds = FlatMap[Key, Int]()
    _ = speeds.insert_or_assign(Key("east", 9), 40)
    _ = speeds.insert_or_assign(Key("east", 14), 50)
    _ = speeds.insert_or_assign(Key("west", 11), 60)
    for row in prefix_window(speeds, String("east"), lower=10):
        print(row.key.second, row.value)
