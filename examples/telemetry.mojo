"""Report byte positions and accumulate two independent telemetry channels."""

from datastructures import TelemetryReader, TelemetryEvent, TelemetryStatus


def main() raises:
    var reader = TelemetryReader(64)

    def report(row: TelemetryEvent):
        if row.status != TelemetryStatus.accepted:
            print("Bad reading at", row.offset, "resume at", row.next)
        else:
            print(row.start, row.x, row.y)

    reader.feed(StringSpan("1,2.").as_bytes(), report)
    reader.feed(StringSpan("5\r\n3,broken\n5,7.5").as_bytes(), report)
    reader.finish(report)
    var (x, y) = reader.moments()
    print(x.count(), x.mean(), y.mean())
