from datastructures import FlatMap, MapEntry


def main() raises:
    comptime Row = MapEntry[Int, String]
    var names = FlatMap[Int, String]()
    _ = names.insert_or_assign(2, "old")
    var changes: List[Row] = [Row(1, "one"), Row(2, "first"), Row(2, "last")]
    print(names.upsert_sorted(changes^))
    for row in names.entries_view():
        print(row.key, row.value)
