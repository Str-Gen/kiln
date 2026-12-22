"""Read and write record streams with stable source positions."""

from datastructures import (
    parse_ini,
    CSVWriter,
    CSVReader,
    CSVRow,
    CSVField,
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

    var fields: List[CSVField] = [CSVField(0, [97, 44, 98]), CSVField(0, [])]
    var writer = CSVWriter(fields[:])
    var bytes = List[UInt8](length=3, fill=0)
    while not writer.done():
        var k = writer.write(Span(bytes))
        print(bytes[:k])

    var config = parse_ini("title=demo\n[paths]\nroot = /tmp\n")
    print(config["paths"]["root"])
