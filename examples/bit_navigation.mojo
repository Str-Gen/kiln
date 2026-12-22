from datastructures import DynamicBitSet


def main() raises:
    var pending = DynamicBitSet(130)
    print(pending.find_first() == len(pending))
    pending.set(1)
    pending.set(128)
    for job in pending.set_bits():
        print(job)
