"""Individual paired rows, bulk ingestion and merges of prepared 64-row summaries."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from datastructures import PairedStats
from summary_inputs import reading
from summary_timing import measure, score
from timing import header


def _run[
    width: Int
](
    x: ImmSpan[Float64, _],
    y: ImmSpan[Float64, _],
    parts: ImmSpan[PairedStats, _],
    mode: Int,
) raises:
    def one() raises {x, y, parts} -> Float64:
        var s = PairedStats()
        comptime if width == -2:
            for part in black_box(parts):
                s.merge(part)
        elif width == 0:
            var a = black_box(x)
            var b = black_box(y)
            for i in range(len(a)):
                s.update(a[i], b[i])
        else:
            s.update_all[width](black_box(x), black_box(y))
        keep(s)
        var a = s.x_stats()
        var b = s.y_stats()
        return (
            score(a.mean())
            + score(b.mean())
            + score(a.population_variance())
            + score(b.population_variance())
            + score(s.population_covariance())
        )

    measure(len(x), mode, width, max(2, 8192 // len(x)), one)


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        for mode in range(3):
            var x = List[Float64](capacity=n)
            var y = List[Float64](capacity=n)
            var parts = List[PairedStats]()
            for i in range(n):
                x.append(reading(i, 0, mode))
                y.append(reading(i, 1, mode))
                if i % 64 == 0:
                    parts.append(PairedStats())
                parts[i // 64].update(x[i], y[i])
            comptime for width in [0, 1, 2, 4, 8, -2]:
                _run[width](x, y, parts, mode)
