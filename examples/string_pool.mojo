from datastructures import StringPool


def main() raises:
    var symbols = StringPool()
    var name = symbols.intern("count")
    print(name == symbols.intern("count"))
    print(symbols.resolve(name))
    var empty = symbols.intern("")
    print(symbols.resolve(empty))
