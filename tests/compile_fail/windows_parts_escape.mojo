"""Path iterators keep borrowing their backing text across advances."""

from datastructures import WindowsPath


def main() raises:
    var path = WindowsPath("D:/first")
    var pieces = path.parts[16]()
    path = WindowsPath("D:/next")
    print(pieces.__next__(), path)
