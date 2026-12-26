import Testing
@testable import NuimoCore

@Test func onlyTheNewestValueWaits() {
    var values = LatestOnly<Int>()
    #expect(values.submit(1) == 1)
    #expect(values.submit(2) == nil)
    #expect(values.submit(3) == nil)
    #expect(values.finished() == 3)
    #expect(values.submit(4) == nil)
    #expect(values.finished() == 4)
    #expect(values.finished() == nil)
    #expect(values.submit(5) == 5)
}
