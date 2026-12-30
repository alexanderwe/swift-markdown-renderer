extension RandomAccessCollection {
    /// Returns the first index for which a predicate holds, assuming it holds for all indices after that one.
    func partitioningIndex(where predicate: (Element) -> Bool) -> Index {
        var lower = startIndex
        var remaining = count
        while remaining > 0 {
            let half = remaining / 2
            let middle = index(lower, offsetBy: half)
            if predicate(self[middle]) {
                remaining = half
            } else {
                lower = index(after: middle)
                remaining -= half + 1
            }
        }
        return lower
    }
}
