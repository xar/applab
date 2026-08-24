public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content: View>: View {
    let elements: [Data.Element]
    let makeContent: (Data.Element) -> Content

    public var body: Never { fatalError() }
}

extension ForEach: StructuralView {
    var structuralChildren: [any View] { elements.map(makeContent) }
}

extension ForEach where ID == Data.Element.ID, Data.Element: Identifiable {
    public init(_ data: Data, @ViewBuilder content: @escaping (Data.Element) -> Content) {
        self.elements = Array(data)
        self.makeContent = content
    }
}

extension ForEach {
    public init(_ data: Data, id: KeyPath<Data.Element, ID>,
                @ViewBuilder content: @escaping (Data.Element) -> Content) {
        self.elements = Array(data)
        self.makeContent = content
    }
}

extension ForEach where Data == Range<Int>, ID == Int {
    public init(_ data: Range<Int>, @ViewBuilder content: @escaping (Int) -> Content) {
        self.elements = Array(data)
        self.makeContent = content
    }
}
