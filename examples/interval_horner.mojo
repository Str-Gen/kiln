from datastructures import (
    RealInterval,
    IntervalRelation,
    interval_horner,
    interval_horner_many,
)


def main():
    var c = [RealInterval(-2), RealInterval(0), RealInterval(1)]
    var x = [RealInterval(1, 1.25), RealInterval(1.4, 1.5)]
    var y = interval_horner_many[2](c, x)
    print(y[0].certainly[IntervalRelation.lt](RealInterval(0)))
    print(
        interval_horner(c, x[1]).possibly[IntervalRelation.eq](RealInterval(0))
    )
