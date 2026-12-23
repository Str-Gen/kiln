from datastructures import BucketQueue


def main() raises:
    var q = BucketQueue[String](4097)
    q.push(4096, "later")
    q.push(1, "first")
    q.push(1, "second")
    while len(q):
        var item = q.pop()
        print(item.priority, item.value)
