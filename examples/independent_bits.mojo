from datastructures import IndependentBitsEngine, MT19937


def main():
    var engine = IndependentBitsEngine[MT19937, 64](MT19937())
    print(engine.next_word())
    print(engine.next_word())
