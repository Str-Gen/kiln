"""Split drive-relative, rooted and network names on any host."""

from datastructures import WindowsPath


def main() raises:
    for s in ["C:log", "C:/log", "/log", "//server/share/log"]:
        var p = WindowsPath(s)
        print(
            p,
            p.root_name(),
            p.root_directory(),
            p.relative_path(),
            p.is_absolute(),
        )
