"""Keep the first byte of a whitespace run or replace the run."""
from datastructures import trim_runs, trim_fill


def main() raises:
    var data = StringSpan(" \tred  green\t  blue\r\n").as_bytes()
    var joiner = StringSpan("::").as_bytes()
    print(String(from_utf8=trim_runs[16](data)))
    print(String(from_utf8=trim_fill[16](data, joiner)))
