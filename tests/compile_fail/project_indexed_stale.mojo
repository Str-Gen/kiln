"""A lazy projection retains its source element origin."""
from std.collections import ImmSpan
from datastructures import indexed_view, project_indexed


def _add(k: Int, x: Int) raises -> Int:
    return k + x


def main() raises:
    var input: List[Int] = [2, 3, 7]
    var cursor = project_indexed(indexed_view(ImmSpan(input)), _add)
    input.append(9)
    print(cursor.pull().value())
