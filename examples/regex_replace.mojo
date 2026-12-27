from datastructures import ByteRegex


def main() raises:
    var spaces = ByteRegex("\\s+")
    var line = StringSpan("once  upon\ta   time")
    var output = spaces.replace(line.as_bytes(), StringSpan(" ").as_bytes())
    print(String(from_utf8=output))
