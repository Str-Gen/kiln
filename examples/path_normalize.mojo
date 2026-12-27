from datastructures import PosixPath


def main() raises:
    var p = PosixPath("/work/./src//old/../main.mojo")
    print(p.lexically_normal())
