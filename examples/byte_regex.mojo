from datastructures import ByteRegex


def main() raises:
    var code = ByteRegex("^[A-Z]+-[0-9]+$")
    print(code.full_match("SKU-274"))
    print(code.full_match("SKU-"))
