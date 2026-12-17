import LocalAuthentication

/// Checks that the Mac's owner is the one asking, with the system's own prompt
/// for Touch ID or the login password. The app never sees either.
enum DeviceOwner {
    /// False on a Mac without a password, where there is nothing to check.
    static var canBeConfirmed: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    /// Returns false if the prompt was cancelled.
    static func confirm(reason: String) async throws -> Bool {
        do {
            return try await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch let error as LAError where [.userCancel, .systemCancel, .appCancel].contains(error.code) {
            return false
        }
    }
}
