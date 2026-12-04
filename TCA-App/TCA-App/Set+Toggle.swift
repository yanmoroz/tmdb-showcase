nonisolated extension Set {
    mutating func toggle(_ element: Element, to isMember: Bool) {
        if isMember {
            insert(element)
        } else {
            remove(element)
        }
    }
}
