"""Collapse separators and parent steps with protected drive and share roots."""

from datastructures import WindowsPath


def main() raises:
    var texts: List[String] = [
        "D:/a/../b",
        "//srv/share/../../x",
        "C:../../backup",
    ]
    for text in texts:
        print(WindowsPath(text).lexically_normal[16]())
