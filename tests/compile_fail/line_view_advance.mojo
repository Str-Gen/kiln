"""A line cannot escape the next mutation of its owner."""
from datastructures import LineSplitter


def main() raises:
    var splitter = LineSplitter()
    _ = splitter.feed("abc\n".as_bytes())
    var line = splitter.current()
    splitter.advance()
    print(line.data[0])
