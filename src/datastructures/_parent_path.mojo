"""Checked walks up a predecessor array."""


def _parent_path(
    parents: List[Int], reachable: Bool, vertex: Int
) raises -> List[Int]:
    # Source first. Require a valid vertex. Edited parents that leave the
    # array or never end raise instead of reading out of bounds or looping.
    var path = List[Int]()
    if not reachable:
        return path^
    var n = len(parents)
    var v = vertex
    while v != -1:
        if v < 0 or v >= n or len(path) == n:
            raise Error("invalid path predecessor")
        path.append(v)
        v = parents[v]
    path.reverse()
    return path^
