from datastructures import WindowsPath


def main() raises:
    var p = WindowsPath("C:/tmp/.log.1")
    print(p.stem(), p.extension())
