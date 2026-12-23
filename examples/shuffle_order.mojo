from datastructures import ShuffleOrderEngine, MT19937


def main():
    var e = ShuffleOrderEngine[MT19937, 97](MT19937())
    print(e.next_word())
    print(e.next_word())
