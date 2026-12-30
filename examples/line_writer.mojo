"""Add a prompt, then emit the result two bytes at a time."""
from std.collections import MutSpan
from datastructures import LineWriter, LineRewrite, LineView, LineEnding


@fieldwise_init
struct Prompt(LineRewrite):
    def rewrite(mut self, line: LineView[_], mut output: List[UInt8]):
        output.extend("> ".as_bytes())
        output.extend(line.data)


def main() raises:
    var writer = LineWriter(Prompt())
    writer.stage(LineView(0, "OK".as_bytes(), LineEnding.lf))
    var buffer = List[UInt8](length=2, fill=0)
    while writer.pending():
        var n = writer.drain(MutSpan(buffer))
        print(String(from_utf8=buffer[:n]), end="")
