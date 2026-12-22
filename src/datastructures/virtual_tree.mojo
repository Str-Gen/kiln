"""Compressed paths among marked vertices. See docs/blue1/virtual_tree.md."""

from std.sys import size_of
from ._compressed_fenwick import _unique_coordinates
from .euler_lca import EulerLCA


@fieldwise_init
struct VirtualTree(Copyable, Movable):
    """Owned parallel Lists in preorder. Parents index these Lists.

    Roots have parent -1 and length zero. Other lengths count original
    edges to the parent. Copy and storage are linear in output size.
    """

    var vertices: List[Int]
    var parents: List[Int]
    var lengths: List[Int]


def virtual_tree(index: EulerLCA, marked: List[Int]) raises -> VirtualTree:
    """Return one compressed tree per represented component.

    Include each distinct mark and all necessary LCAs. Borrow both inputs,
    returning three empty Lists for no marks. Invalid IDs and excessive
    work buffers raise. O(1+k log(k+1)) worst time and O(1+k) scratch.
    """
    var k = len(marked)
    if k > Int.max // size_of[Int]() // 2:
        raise Error("virtual tree workspace exceeds storage")
    ref f = index._forest
    var raw = List[Int](capacity=k)
    for v in marked:
        raw.append(f.position(v))
    var order = _unique_coordinates(raw^)
    var augmented = List[Int](capacity=2 * len(order))
    for i in range(len(order)):
        if i:
            if case .some(w) = index.lca(
                f._vertices[order[i - 1]], f._vertices[order[i]]
            ):
                augmented.append(f._position[w])
        augmented.append(order[i])
    var closure = _unique_coordinates(augmented^)
    var n = len(closure)
    var vertices = List[Int](capacity=n)
    var parents = List[Int](capacity=n)
    var lengths = List[Int](capacity=n)
    var path = List[Int](capacity=n)
    for i in range(n):
        var pos = closure[i]
        var v = f._vertices[pos]
        var parent = -1
        var distance = 0
        while len(path):
            var j = path[len(path) - 1]
            var u = vertices[j]
            if pos < closure[j] + f._size[u]:
                parent = j
                distance = f._depth[v] - f._depth[u]
                break
            _ = path.pop()
        vertices.append(v)
        parents.append(parent)
        lengths.append(distance)
        path.append(i)
    return VirtualTree(vertices^, parents^, lengths^)
