from std.sys import Endian
from datastructures import ArchiveWriter, ArchiveVariant, ArchiveScalar


def main() raises:
    comptime C = ArchiveVariant[
        ArchiveScalar[.int16], ArchiveScalar[.int16, Endian.big]
    ]
    var w = ArchiveWriter()
    w.put[C](C.Value(Int16(1)))
