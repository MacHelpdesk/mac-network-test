import Foundation
import Testing
@testable import NetworkDiagnosis

struct DeadlineTests {
    @Test func `Work that finishes in time returns its value`() {
        #expect(Deadline.run(seconds: 5) { 42 } == 42)
    }

    @Test func `Work that takes too long returns nil at the deadline, without waiting for it`() {
        let clock = ContinuousClock()
        let start = clock.now
        let result = Deadline.run(seconds: 0.2) {
            Thread.sleep(forTimeInterval: 5)
            return 42
        }
        #expect(result == nil)
        #expect(clock.now - start < .seconds(4))
    }
}
