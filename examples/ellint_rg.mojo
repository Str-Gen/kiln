from datastructures import ellint_rg, ellint_rg_many


def main() raises:
    var major = Float64(4)
    var minor = Float64(3)
    print("Ellipse perimeter", 8 * ellint_rg(0, minor * minor, major * major))
    var a: List[Float64] = [0, 0, 1]
    var b: List[Float64] = [0, 1, 1]
    var c: List[Float64] = [1, 1, 1]
    print(ellint_rg_many[4](a, b, c))
