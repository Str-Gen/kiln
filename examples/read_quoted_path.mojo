from datastructures import read_quoted_path


def main() raises:
    var line = String(' "data/one file" other')
    var first = read_quoted_path(line)
    var second = read_quoted_path(line, first.next)
    print(first.text, second.text)
