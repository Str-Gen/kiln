from datastructures import ByteRegex


def main() raises:
    var language = ByteRegex("(ab|b)+c?")
    print(language.full_match("abbabc"))
    print(language.full_match("abx"))
