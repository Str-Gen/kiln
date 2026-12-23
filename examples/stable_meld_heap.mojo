from datastructures import StableMeldHeap


def main() raises:
    var a = StableMeldHeap[String]()
    var b = StableMeldHeap[String]()
    a.push(2, "receiver")
    b.push(2, "donor")
    b.push(1, "urgent")
    a.meld(b)
    while len(a):
        print(a.pop().value)
