"""Collect selected JSON values across arbitrary packet cuts."""

from datastructures import JSONFieldStream, JSONFieldPart


def main() raises:
    var names: List[String] = ["reading", "ok"]
    var query = JSONFieldStream(names, 8)
    var value = List[UInt8]()
    var values = List[List[UInt8]]()
    var fields = List[Int]()
    for packet in ['[{"read', 'ing":-12.', '5,"ignore":[1],"ok":true}]']:
        var bytes = StringSpan(packet).as_bytes()
        var base = query.consumed()

        def collect(
            part: JSONFieldPart,
        ) {base, bytes, mut value, mut fields, mut values}:
            value.extend(bytes[part.start - base : part.end - base])
            if part.is_final:
                fields.append(part.field)
                values.append(value.copy())
                value.clear()

        query.feed(bytes, collect)
    query.finish()
    for i in range(len(values)):
        print(names[fields[i]], String(from_utf8=values[i][:]))
