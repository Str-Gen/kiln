"""A bulk transfer must not choose arbitrary winners after reprojection."""

from datastructures import PointerKey, PointerHashSet


struct ById(PointerKey):
    comptime Element = Int
    comptime Key = Int

    @staticmethod
    def key(value: Int) -> Int:
        return value


struct ByParity(PointerKey):
    comptime Element = Int
    comptime Key = Int

    @staticmethod
    def key(value: Int) -> Int:
        return value % 2


def main() raises:
    var source = PointerHashSet[ById]()
    var target = PointerHashSet[ByParity]()
    _ = target.merge(source)
