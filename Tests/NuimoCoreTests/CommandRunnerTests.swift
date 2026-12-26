import Foundation
import Testing
@testable import NuimoCore

private func run(_ command: String, timeout: Double = 5) async -> CommandRunner.Result {
    let runner = CommandRunner()
    return await withCheckedContinuation { done in
        _ = runner.run(command, timeout: timeout) { done.resume(returning: $0) }
    }
}

@Test func reportsOutputAndStatus() async {
    #expect(await run("echo out; echo err >&2") == .succeeded(output: "out\nerr"))
    #expect(await run("echo broken; exit 3") == .failed(status: 3, output: "broken"))
}

@Test func aLargeOutputDoesNotBlock() async {
    guard case .succeeded(let output) = await run("head -c 300000 /dev/zero | tr '\\0' x") else {
        Issue.record("did not succeed")
        return
    }
    #expect(output.count == 300_000)
}

@Test func endsACommandThatTakesTooLong() async {
    let start = ContinuousClock.now
    #expect(await run("echo started; exec sleep 20", timeout: 0.3) == .timedOut(output: "started"))
    #expect(ContinuousClock.now - start < .seconds(3))
}

@Test func onlyOneCommandAtATime() async {
    let runner = CommandRunner()
    let first = await withCheckedContinuation { (done: CheckedContinuation<CommandRunner.Result, Never>) in
        #expect(runner.run("sleep 0.3; echo first", timeout: 5) { done.resume(returning: $0) })
        #expect(!runner.run("echo second", timeout: 5) { _ in Issue.record("the second command ran") })
    }
    #expect(first == .succeeded(output: "first"))
    let third = await withCheckedContinuation { done in
        #expect(runner.run("echo third", timeout: 5) { done.resume(returning: $0) })
    }
    #expect(third == .succeeded(output: "third"))
}
