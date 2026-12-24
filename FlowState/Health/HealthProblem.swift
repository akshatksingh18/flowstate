import Foundation
import HealthKit

/// Why a Health read failed, in words a person can act on, to follow "couldn't be read from Health: ".
enum HealthProblem {
    static func words(_ error: Error) -> String {
        switch (error as? HKError)?.code {
        case .errorAuthorizationNotDetermined: "Apple Health isn't connected yet."
        case .errorDatabaseInaccessible: "unlock your iPhone and try again."
        default: error.localizedDescription
        }
    }

    /// True until Health is connected: an optional reading is then only missing, not a failure to report.
    static func isUnconnected(_ error: Error) -> Bool { (error as? HKError)?.code == .errorAuthorizationNotDetermined }
}
