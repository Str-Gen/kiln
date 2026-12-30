from datastructures import CauchySampler, MT19937


def main() raises:
    var engine = MT19937(254)
    var law = CauchySampler(2, 0.5)
    print(law.sample(engine))
    var probabilities: List[Float64] = [0.25, 0.5, 0.75]
    print(law.from_units[4](probabilities))
