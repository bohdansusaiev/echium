import Foundation
import Security

/// Who signed an app on disk, and whether it's still as they signed it.
public struct CodeIdentity {
    private let code: SecStaticCode

    public init?(of bundle: URL) {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(bundle as CFURL, [], &code) == errSecSuccess, let code else { return nil }
        self.code = code
    }

    /// What macOS goes by to tell that code is this app: its signer and bundle id or, signed ad hoc, this exact build.
    public var requirement: SecRequirement? {
        var requirement: SecRequirement?
        SecCodeCopyDesignatedRequirement(code, [], &requirement)
        return requirement
    }

    public var requirementText: String? {
        var text: CFString?
        guard let requirement, SecRequirementCopyString(requirement, [], &text) == errSecSuccess else { return nil }
        return text as String?
    }

    /// Signed with a certificate, so that the next version can be told to come from the same signer.
    public var hasSigner: Bool {
        var info: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSSigningInformation)
        guard SecCodeCopySigningInformation(code, flags, &info) == errSecSuccess,
              let certificates = (info as? [String: Any])?[kSecCodeInfoCertificates as String] as? [Any]
        else { return false }
        return !certificates.isEmpty
    }

    /// `codesign --verify --strict --deep`, for every architecture; and with a requirement, that it meets that.
    public func isIntact(meeting requirement: SecRequirement? = nil) -> Bool {
        let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures | kSecCSCheckNestedCode)
        return SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess
    }
}
