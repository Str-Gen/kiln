from datastructures import Box, packed_r_tree


def main() raises:
    var parcels: List[Box[2]] = [Box[2]([0.0, 0.0], [3.0, 5.0])]
    var names: List[String] = ["station"]
    var index = packed_r_tree[16](parcels, names)
    print(index.query(Box[2]([3.0, 5.0], [3.0, 5.0]))[0].value)
    print(index.remove(0), len(index))
