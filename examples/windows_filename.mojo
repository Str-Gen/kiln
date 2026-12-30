from datastructures import WindowsPath


def main() raises:
    var p = WindowsPath("C:logs\\run.txt")
    print(p.filename[16]())
