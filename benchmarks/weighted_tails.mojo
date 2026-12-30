"""Weighted lower tails on distinct keys with paired, owned columns."""

from std.benchmark import keep
from std.math import round
from std.os import abort
from datastructures import WeightedTailStats
from timing import header, measure


@fieldwise_init
struct _Input(Copyable, Movable):
    var key: Float64
    var weight: Float64
    var columns: Array[Float64, 2]


enum _Query(Equatable, ImplicitlyCopyable):
    case cut
    case whole
    case columns
    case relative
    case coherent
    case partial_columns


def _build(rows: List[_Input]) raises -> WeightedTailStats[2]:
    var a = WeightedTailStats[2](len(rows) // 4)
    for row in rows:
        a.update(row.key, row.weight, variates=row.columns)
    return a^


def _code(x: Float64) -> Int:
    return Int(round(64 * x))


def _p(i: Int) -> Float64:
    return Float64(1 + i % 16) / 128


def _run(n: Int) raises:
    var word = UInt64(20261230)
    var rows = List[_Input](capacity=n)
    for i in range(n):
        word = word * 6364136223846793005 + 1442695040888963407
        var x = Float64((Int((word >> 32) % 201) - 100) * n + i)
        rows.append(
            _Input(x, Float64(4 + i % 4) / 4, [3 * x - 5, Float64(i - 7)])
        )
    var cold = max(12, 32768 // n)
    var calls = min(512, max(64, 131072 // n))

    def ingest(i: Int) {imm rows} -> Int:
        try:
            var a = _build(rows)
            keep(a)
            return a.count()
        except:
            abort("invalid row")

    def first(i: Int) {imm rows} -> Int:
        try:
            return _code(_build(rows).snapshot().quantile(_p(i)))
        except:
            abort("short tail")

    measure("ingest", n, "native", cold, ingest)
    measure("ingest-cut", n, "native", cold, first)
    var stream = _build(rows)

    comptime for indexed in [False, True]:
        comptime variant = "indexed" if indexed else "native"

        def freeze(i: Int) {imm stream} -> Int:
            var q = stream.snapshot(index_means=indexed)
            keep(q)
            return len(q)

        measure("snapshot", n, variant, cold, freeze)
        var fixed = stream.snapshot(index_means=indexed)
        comptime for op in [
            _Query.cut,
            _Query.whole,
            _Query.columns,
            _Query.relative,
            _Query.coherent,
            _Query.partial_columns,
        ]:

            def run(i: Int) {imm fixed} -> Int:
                try:
                    var p = _p(i)
                    comptime match op:
                        case .cut:
                            return _code(fixed.quantile(p))
                        case .whole:
                            return _code(fixed.whole_mean(p))
                        case .coherent:
                            return _code(fixed.coherent_mean(p))
                        case .partial_columns:
                            var v = fixed.coherent_variate_means(p)
                            return _code(v[0]) + _code(v[1])
                        case .columns | .relative:
                            var v = fixed.variate_means(
                                p, relative=op == _Query.relative
                            )
                            return _code(v[0]) + _code(v[1])
                except:
                    abort("invalid query")

            comptime match op:
                case .cut:
                    measure("cut", n, variant, 8192, run)
                case .whole:
                    measure("whole", n, variant, calls, run)
                case .columns:
                    measure("columns", n, variant, calls, run)
                case .relative:
                    measure("relative", n, variant, calls, run)
                case .coherent:
                    measure("coherent", n, variant, calls, run)
                case .partial_columns:
                    measure("coherent-columns", n, variant, calls, run)


def main() raises:
    header()
    for n in [64, 1024, 8192]:
        _run(n)
