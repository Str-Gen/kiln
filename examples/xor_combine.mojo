from datastructures import XorCombineEngine, MT19937


def main():
    var e = XorCombineEngine[MT19937, MT19937, 0, 32](MT19937(1), MT19937(2))
    print(e.next_word())
    print(e.next_word())
