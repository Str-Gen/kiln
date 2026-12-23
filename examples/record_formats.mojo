"""Read and write record streams with stable source positions."""

from datastructures import (
    JSONLine,
    JSONLineWriter,
    JSONLinesReader,
    parse_ini,
    JSONDocument,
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

    var lines = JSONLinesReader()

    def report(line: JSONLine):
        print(line.number, line.start, Bool(line.document))

    lines.feed(StringSpan("true\nbad\nnull").as_bytes(), report)
    lines.finish(report)
    var doc = JSONDocument(StringSpan("[ 1, 2 ]").as_bytes())
    var sink = JSONLineWriter(doc)
    while not sink.done():
        var n = sink.write(Span(bytes))
        print(bytes[:n])
