from datastructures import integrate_unit_square


def main() raises:
    def area(x: Float64, y: Float64) -> Float64:
        return x * x + y * y

    var result = integrate_unit_square(area)
    print(result.value, result.error_estimate, result.status)
    print(result.levels, result.evaluations)
