"""Evaluate the ultraspherical family and a custom three-term basis."""
from datastructures import (
    gegenbauer,
    gegenbauer_many,
    RecurrencePlan,
    RecurrenceStep,
    ThreeTermRecurrence,
)


@fieldwise_init
struct SecondKind(ThreeTermRecurrence):
    def coefficients(self, k: Int) -> RecurrenceStep:
        # U[k] = 2*x*U[k-1] - U[k-2].
        return RecurrenceStep(2, 0, 1, 1)


def main() raises:
    var x: List[Float64] = [-1, -0.5, 0, 0.5, 1]
    print(gegenbauer(3, 1.5, 0.25))
    print(gegenbauer_many[4](5, 1, x))
    var plan = RecurrencePlan(5, SecondKind())
    print(plan.values[4](x))
