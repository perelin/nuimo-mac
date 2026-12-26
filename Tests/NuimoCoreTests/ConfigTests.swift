import Foundation
import Testing
@testable import NuimoCore

private func parse(_ json: String) throws(ConfigError) -> Config { try Config(json: Data(json.utf8)) }

private func message(_ json: String) -> String {
    do throws(ConfigError) { _ = try parse(json); return "" } catch { return error.description }
}

@Test func theDefaultFileIsTheDefault() throws {
    let config = try parse(Config.defaultFile)
    #expect(config.dialSpeed == 1 && config.holdSeconds == 0.5 && config.commandTimeoutSeconds == 60)
    for gesture in Gesture.allCases {
        #expect(config.action(for: gesture) == Config().action(for: gesture))
    }
    #expect(try parse("{}") == Config())
}

@Test func missingFieldsKeepTheirDefault() throws {
    let config = try parse(#"{"actions":{"press":"none","tapTop":{"command":"echo hi"}},"dialSpeed":2}"#)
    #expect(config.action(for: .press) == .none)
    #expect(config.action(for: .tapTop) == .command("echo hi"))
    #expect(config.action(for: .hold) == .mute)
    #expect(config.action(for: .tapLeft) == .none)
    #expect(config.dialSpeed == 2)
    #expect(config.holdSeconds == 0.5)
}

@Test func errorsNameThePlace() {
    #expect(message(#"{"dialSped":2}"#) == "dialSped: unknown setting")
    #expect(message(#"{"dialSpeed":0}"#).hasPrefix("dialSpeed: must be between"))
    #expect(message(#"{"dialSpeed":"fast"}"#).hasPrefix("dialSpeed: "))
    #expect(message(#"{"actions":{"pres":"mute"}}"#).hasPrefix("actions.pres: unknown gesture"))
    #expect(message(#"{"actions":{"press":"louder"}}"#).hasPrefix("actions.press: use one of"))
    #expect(message(#"{"actions":{"press":{"command":""}}}"#).hasPrefix("actions.press: use one of"))
    #expect(message(#"{"actions":{"press":{"text":"x"}}}"#).hasPrefix("actions.press: use one of"))
    #expect(!message("{\n  \"dialSpeed\": 1,,\n}").isEmpty)
    #expect(!message("").isEmpty)
}
