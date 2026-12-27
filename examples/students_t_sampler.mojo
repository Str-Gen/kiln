from datastructures import StudentsTSampler, MT19937


def main() raises:
    var stream = MT19937(71)
    var errors = StudentsTSampler(7)
    for _ in range(4):
        print(errors.sample(stream))
