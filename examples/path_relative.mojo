from datastructures import PosixPath


def main() raises:
    var p = PosixPath("/work/data/set.csv")
    var base = PosixPath("/work/src")
    var relative = p.lexically_relative(base)
    if relative:
        print(relative.value())
    print(p.lexically_proximate(PosixPath("src")))
