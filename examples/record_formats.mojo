"""Read and write record streams with stable source positions."""

from datastructures import (
    CSVReader,
    CSVRow,
)


def main() raises:
    var reader = CSVReader()

    def show(row: CSVRow):
        print(row.start, row.ending)
        for field in row.fields:
            print(field.start, field.data)

    reader.feed(StringSpan('name,"two\r').as_bytes(), show)
    reader.feed(StringSpan('\nlines"\r\n').as_bytes(), show)
    reader.finish(show)
