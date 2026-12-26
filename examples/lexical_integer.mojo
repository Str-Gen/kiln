from datastructures import IntegerField, BooleanField


def main() raises:
    var port = IntegerField[.uint16]()
    print(port.convert(StringSpan("+8080").as_bytes()))
    print(Bool(port.try_convert(StringSpan("8080/tcp").as_bytes())))
    print(BooleanField().convert(StringSpan("001").as_bytes()))
