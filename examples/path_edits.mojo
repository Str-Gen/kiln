from datastructures import PosixPath


def main() raises:
    var p = PosixPath("/reports").join("year.csv")
    print(p.replace_extension("json"))
    print(p.replace_filename("summary.txt"))
