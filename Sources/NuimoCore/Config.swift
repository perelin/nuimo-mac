import Foundation

public enum Action: Equatable, Sendable {
    case none, playPause, nextTrack, previousTrack, mute
    /// Run by zsh.
    case command(String)

    fileprivate static let simple: [String: Action] = [
        "none": .none, "playPause": .playPause, "nextTrack": .nextTrack,
        "previousTrack": .previousTrack, "mute": .mute,
    ]
}

public struct Config: Equatable, Sendable {
    /// 1 means that a full turn of the dial covers the whole volume range.
    public var dialSpeed = 1.0
    public var holdSeconds = 0.5
    public var commandTimeoutSeconds = 60.0
    public var actions = defaultActions

    public init() {}

    /// Edge taps are off: a swipe can also register as a tap.
    public static let defaultActions: [Gesture: Action] = [
        .press: .playPause,
        .hold: .mute,
        .swipeLeft: .previousTrack,
        .swipeRight: .nextTrack,
        .swipeUp: .command("~/.local/bin/desk stand1"),
        .swipeDown: .command("~/.local/bin/desk sit"),
    ]

    public func action(for gesture: Gesture) -> Action { actions[gesture] ?? .none }

    public static let defaultFile = """
    {
      "dialSpeed": 1.0,
      "holdSeconds": 0.5,
      "commandTimeoutSeconds": 60,
      "actions": {
        "press": "playPause",
        "hold": "mute",
        "swipeLeft": "previousTrack",
        "swipeRight": "nextTrack",
        "swipeUp": { "command": "~/.local/bin/desk stand1" },
        "swipeDown": { "command": "~/.local/bin/desk sit" }
      }
    }

    """
}

public struct ConfigError: Error, Equatable, CustomStringConvertible {
    public let description: String
}

extension Config {
    /// Missing fields keep their default. Anything unknown is an error, because a typo would
    /// otherwise go unnoticed.
    public init(json: Data) throws(ConfigError) {
        do {
            self = try JSONDecoder().decode(ConfigFile.self, from: json).config
        } catch let error as DecodingError {
            throw ConfigError(description: Self.explain(error))
        } catch {
            throw ConfigError(description: error.localizedDescription)
        }
    }

    private static func explain(_ error: DecodingError) -> String {
        let context: DecodingError.Context
        switch error {
        case .typeMismatch(_, let found), .valueNotFound(_, let found), .keyNotFound(_, let found), .dataCorrupted(let found):
            context = found
        @unknown default:
            return error.localizedDescription
        }
        let place = context.codingPath.map(\.stringValue).joined(separator: ".")
        let syntax = (context.underlyingError as NSError?)?.userInfo[NSDebugDescriptionErrorKey] as? String
        let reason = syntax ?? context.debugDescription
        return place.isEmpty ? reason : "\(place): \(reason)"
    }
}

private struct ConfigFile: Decodable {
    var config = Config()

    private struct Key: CodingKey {
        let stringValue: String
        let intValue: Int? = nil
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    init(from decoder: Decoder) throws {
        let file = try decoder.container(keyedBy: Key.self)
        for key in file.allKeys {
            switch key.stringValue {
            case "dialSpeed": config.dialSpeed = try Self.number(file, key, 0.1...10)
            case "holdSeconds": config.holdSeconds = try Self.number(file, key, 0.1...5)
            case "commandTimeoutSeconds": config.commandTimeoutSeconds = try Self.number(file, key, 1...3600)
            case "actions":
                let actions = try file.nestedContainer(keyedBy: Key.self, forKey: key)
                for name in actions.allKeys {
                    guard let gesture = Gesture(rawValue: name.stringValue) else {
                        throw Self.error(actions, name, "unknown gesture, use one of \(Gesture.allCases.map(\.rawValue).joined(separator: ", "))")
                    }
                    config.actions[gesture] = try Self.action(actions, name)
                }
            default:
                throw Self.error(file, key, "unknown setting")
            }
        }
    }

    private static func number(_ container: KeyedDecodingContainer<Key>, _ key: Key, _ range: ClosedRange<Double>) throws -> Double {
        let value = try container.decode(Double.self, forKey: key)
        guard range.contains(value) else {
            throw error(container, key, "must be between \(range.lowerBound) and \(range.upperBound)")
        }
        return value
    }

    private static func action(_ container: KeyedDecodingContainer<Key>, _ key: Key) throws -> Action {
        if let name = try? container.decode(String.self, forKey: key) {
            if let action = Action.simple[name] { return action }
        } else if let object = try? container.decode([String: String].self, forKey: key),
                  object.count == 1, let command = object["command"], !command.isEmpty {
            return .command(command)
        }
        throw error(container, key, "use one of \(Action.simple.keys.sorted().joined(separator: ", ")) or { \"command\": \"…\" }")
    }

    private static func error(_ container: KeyedDecodingContainer<Key>, _ key: Key, _ reason: String) -> DecodingError {
        .dataCorrupted(.init(codingPath: container.codingPath + [key], debugDescription: reason))
    }
}
