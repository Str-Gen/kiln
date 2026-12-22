"""Read each plan in original input coordinates."""

from datastructures import (
    MatrixShape,
    matrix_chain,
    Booking,
    assign_rooms,
    WeightedJob,
    weighted_schedule,
)


def main() raises:
    var jobs: List[WeightedJob] = [
        WeightedJob(2, 6, 5),
        WeightedJob(0, 2, 4),
        WeightedJob(0, 6, 8),
    ]
    var plan = weighted_schedule(jobs)
    print(plan.reward, plan.jobs)  # 9, [1,0]
    var bookings: List[Booking] = [
        Booking(2, 6),
        Booking(0, 2),
        Booking(0, 6),
        Booking(4, 4),
    ]
    var plan_rooms = assign_rooms(bookings)
    print(plan_rooms.count, plan_rooms.rooms)
    var factors: List[MatrixShape] = [
        MatrixShape(10, 30),
        MatrixShape(30, 5),
        MatrixShape(5, 60),
    ]
    var chain = matrix_chain(factors)
    print(chain.cost)
    for product in chain.products:
        print(product.first, product.split, product.stop)
