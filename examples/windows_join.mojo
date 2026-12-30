"""A drive-relative suffix appends only on the same drive."""

from datastructures import WindowsPath


def main() raises:
    var prefix = WindowsPath("D:/build/db")
    print(prefix.join("D:logs"))
    print(prefix.join("E:cache"))
    print(prefix.join("\\public"))
