// The icons except `error` and the arrows come from NuimoBar, see THIRD_PARTY.md.
extension LEDPicture {
    public static let playPause = LEDPicture(rows: [
        ".........",
        ".#...#.#.",
        ".##..#.#.",
        ".###.#.#.",
        ".###.#.#.",
        ".###.#.#.",
        ".##..#.#.",
        ".#...#.#.",
        ".........",
    ], seconds: 1.0)

    public static let next = LEDPicture(rows: [
        ".........",
        ".#...#...",
        ".##..##..",
        ".###.###.",
        ".########",
        ".###.###.",
        ".##..##..",
        ".#...#...",
        ".........",
    ], seconds: 1.0)

    public static let previous = LEDPicture(rows: [
        ".........",
        "...#...#.",
        "..##..##.",
        ".###.###.",
        "########.",
        ".###.###.",
        "..##..##.",
        "...#...#.",
        ".........",
    ], seconds: 1.0)

    public static let mute = LEDPicture(rows: [
        ".........",
        "#.......#",
        ".#.....#.",
        "..#...#..",
        "...#.#...",
        "....#....",
        "...#.#...",
        "..#...#..",
        ".#.....#.",
    ], seconds: 1.0)

    public static let dot = LEDPicture(rows: [
        ".........",
        ".........",
        ".........",
        "...###...",
        "...###...",
        "...###...",
        ".........",
        ".........",
        ".........",
    ], seconds: 0.3)

    public static let error = LEDPicture(rows: [
        "....#....",
        "....#....",
        "....#....",
        "....#....",
        "....#....",
        "....#....",
        ".........",
        "....#....",
        "....#....",
    ], seconds: 2.0)

    public static let arrowUp = LEDPicture(rows: [
        "....#....",
        "...###...",
        "..#####..",
        ".#######.",
        "....#....",
        "....#....",
        "....#....",
        "....#....",
        ".........",
    ], seconds: 1.0)

    public static let arrowDown = LEDPicture(rows: [
        ".........",
        "....#....",
        "....#....",
        "....#....",
        "....#....",
        ".#######.",
        "..#####..",
        "...###...",
        "....#....",
    ], seconds: 1.0)

    public static let arrowLeft = LEDPicture(rows: [
        ".........",
        "...#.....",
        "..##.....",
        ".###.....",
        "########.",
        ".###.....",
        "..##.....",
        "...#.....",
        ".........",
    ], seconds: 1.0)

    public static let arrowRight = LEDPicture(rows: [
        ".........",
        ".....#...",
        ".....##..",
        ".....###.",
        ".########",
        ".....###.",
        ".....##..",
        ".....#...",
        ".........",
    ], seconds: 1.0)

    /// Commands have no icon of their own, so the direction of the gesture is shown.
    public static func command(for gesture: Gesture) -> LEDPicture {
        switch gesture {
        case .swipeUp: .arrowUp
        case .swipeDown: .arrowDown
        case .swipeLeft: .arrowLeft
        case .swipeRight: .arrowRight
        default: .dot
        }
    }
}
