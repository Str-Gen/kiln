from datastructures import FixedVectorView, vector_array


def main() raises:
    var data: Array[Float64, 3] = [1, 2, 3]
    var vector = FixedVectorView(data)
    vector[1] = 5
    var owned = vector_array(vector)
    print(owned[0], owned[1], owned[2])
