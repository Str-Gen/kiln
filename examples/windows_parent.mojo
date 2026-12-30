from datastructures import WindowsPath


def main() raises:
    var p = WindowsPath("C:/tmp//notes.txt")
    print(p.parent_path())
