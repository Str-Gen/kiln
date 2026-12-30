"""Read components without copying the path or its names."""

from datastructures import WindowsPath


def main() raises:
    var path = WindowsPath("//data/share\\archive//logs/")
    for part in path.parts[16]():
        print("[", part, "]", sep="")
