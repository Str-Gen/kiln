from datastructures import ByteRegex


def main() raises:
    var tokens = ByteRegex("[a-z]+|[0-9]+")
    print(tokens.find_all("id=381, part=4"))
    print(tokens.find_first("id=381, part=4", 3))
