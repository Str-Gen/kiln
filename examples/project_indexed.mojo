"""A failed field can be reported and skipped without losing the next row."""
from datastructures import indexed_view, project_indexed


def _render(line: Int, value: Int) raises -> String:
    if value < 0:
        raise Error("negative amount")
    return String(line) + " = " + String(value)


def main() raises:
    var values: List[Int] = [50, -3, 20, 90]
    var rows = project_indexed(indexed_view(Span(values), start=1), _render)
    while len(rows):
        try:
            print(rows.pull().value())
        except:
            print("invalid line", rows.position() + 1)
            _ = rows.skip()
