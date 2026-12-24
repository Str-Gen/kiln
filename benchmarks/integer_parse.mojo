"""Time UInt64 prefix parsing with prepared terminated fields."""
from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import IntegerTextError, parse_integer, format_integer


def _sample[
    width: Int
](fields: List[String], base: Int, mode: Int, sample: Int) raises:
    var checksum = UInt64(0)
    var start = perf_counter_ns()
    for token in fields:
        try:
            var x, n = parse_integer[DType.uint64, width](
                token.as_bytes()[1:], base
            )
            checksum += x + UInt64(n)
        except err:
            if case .out_of_range(n) = err:
                checksum += UInt64(n)
            else:
                raise Error("unexpected integer syntax error")
    keep(checksum)
    var elapsed = perf_counter_ns() - start
    if sample >= 0:
        print(
            base,
            mode,
            width,
            sample,
            Float64(elapsed) / Float64(len(fields)),
            checksum,
            sep=",",
        )


def main() raises:
    print("base,mode,width,sample,ns,checksum")
    var buffer = List[UInt8](length=64, fill=0)
    for base in [2, 7, 8, 10, 16, 36]:
        for mode in range(4):
            var fields = List[String](capacity=8192)
            var state = black_box(UInt64(20261223))
            for _ in range(8192):
                state = state * 6364136223846793005 + 1442695040888963407
                var token = String("@")
                if mode >= 2:
                    for _ in range(96):
                        token += "0" if mode == 2 else "1"
                var value = state % 1000 if mode == 0 else state
                var n = format_integer(value, Span(buffer), base)
                # SAFETY: the formatter wrote n ASCII digits.
                token += StringSpan(unsafe_from_utf8=Span(buffer)[:n])
                token += ";"
                fields.append(token^)
            for sample in range(-2, 7):
                comptime for width in [1, 8, 16, 32]:
                    _sample[width](fields, base, mode, sample)
