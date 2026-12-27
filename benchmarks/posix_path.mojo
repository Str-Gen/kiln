"""Lexical path operations on repeated short UTF-8 fields."""
from std.benchmark import keep
from datastructures import PosixPath
from value_timing import header, measure


def _run(n: Int) raises:
    var input = String("/base/") + "src/./x//../" * n + "test.tar.gz"
    var p = PosixPath(input)
    var base = PosixPath("/base/src/config")

    def split() raises {p} -> UInt64:
        var parts = p.parts()
        keep(parts)
        return UInt64(len(parts))

    def edit() raises {p} -> UInt64:
        var next = p.replace_extension("zip")
        keep(next)
        return UInt64(len(next.filename().as_bytes()))

    def normalize() raises {p} -> UInt64:
        var normal = p.lexically_normal()
        keep(normal)
        return UInt64(len(normal.filename().as_bytes()))

    def relative() raises {p, base} -> UInt64:
        var rel = p.lexically_relative(base)
        keep(rel)
        return UInt64(len(rel.value().filename().as_bytes()))

    for j in range(-2, 7):
        measure(0, n, 1, j, split)
        measure(1, n, 1, j, edit)
        measure(2, n, 1, j, normalize)
        measure(3, n, 1, j, relative)


def main() raises:
    header()
    for n in [7, 257, 1027]:
        _run(n)
