"""Time catmull rom construction, individual and grouped queries."""
from std.benchmark import black_box, keep
from datastructures import CatmullRom, InterpolationError
from curve_inputs import control_points
from curve_timing import measure, score, total


def main() raises:
    print("n,mode,width,sample,ns,checksum,work")
    for n in [7, 67, 4099]:
        var data = control_points[3](n, 7)
        var curve = CatmullRom[3](data)
        var times = List[Float64]()
        var knots = List[Float64]()
        for i in range(257):
            var j = (73 * i) % 257
            times.append(curve.max_parameter() * Float64(j) / 256)
            # Direct tangent comparisons use the shared knot domain.
            knots.append(curve.parameter(j * (n - 1) // 256))
        var reps = 8192 // 257
        for sample in range(-2, 7):

            def build() raises InterpolationError {data} -> Float64:
                var path = CatmullRom[3](black_box(data))
                keep(path)
                return Float64(len(path)) + path.max_parameter()

            measure(n, 0, 0, sample, max(2, 4096 // n), build)
            comptime for mode in [1, 2]:

                def direct() raises InterpolationError {
                    curve, times, knots
                } -> Float64:
                    var acc = Float64(0)
                    comptime if mode == 1:
                        for t in black_box(times):
                            acc += score(curve.value(t))
                    else:
                        for t in black_box(knots):
                            acc += score(curve.tangent(t))
                    return acc

                measure(n, mode, 0, sample, reps, direct)
                comptime for w in [1, 2, 4, 8]:

                    def batch() raises InterpolationError {
                        curve, times, knots
                    } -> Float64:
                        comptime if mode == 1:
                            return total(curve.values[w](black_box(times)))
                        else:
                            return total(curve.tangents[w](black_box(knots)))

                    measure(n, mode, w, sample, reps, batch)
