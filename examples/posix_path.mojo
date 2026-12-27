from datastructures import PosixPath


def main() raises:
    var p = PosixPath("/work/logs/archive.tar.gz")
    print(p.parent_path())
    print(p.stem(), p.extension())
    for part in p.parts():
        print(part)
