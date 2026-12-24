#if os(macOS)
    import Security

    /// What this copy of the app was signed to do. Local and CI builds of the Mac app hold no managed entitlements, and
    /// Apple's services turn them away.
    enum Entitlement {
        static func isHeld(_ name: String) -> Bool {
            guard let task = SecTaskCreateFromSelf(nil) else { return false }
            return SecTaskCopyValueForEntitlement(task, name as CFString, nil) as? Bool == true
        }
    }
#endif
