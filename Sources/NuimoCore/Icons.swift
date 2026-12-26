// The icons except `error` come from NuimoBar, see THIRD_PARTY.md.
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
}
