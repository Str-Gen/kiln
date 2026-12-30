from datastructures import (
    DifferentiationError,
    JetFunction,
    TaylorJet,
    evaluation_condition_number,
    jet_condition_numbers,
    relative_condition_number,
)


struct Square(JetFunction):
    @staticmethod
    def evaluate[
        order: Int, width: Int
    ](x: TaylorJet[order, width]) raises DifferentiationError -> TaylorJet[
        order, width
    ]:
        return x * x


def main() raises:
    print(relative_condition_number(3, 9, 6))
    var estimate = evaluation_condition_number(lambda (x: Float64): x * x, 3)
    print(estimate.value, estimate.evaluations, estimate.derivative.status)
    var points: List[Float64] = [-2, 0, 0.125, 1, 2]
    print(jet_condition_numbers[Square, 4](points))
