// The key Fonola's releases are signed with (Ed25519): its private half says a release is the developer's own, which an
// ad-hoc signature can't. Whoever has it can put any program on every Fonola user's Mac: it's never in the repo, only with
// its owner and in the GitHub secret that sign-release.sh reads.
//   swift scripts/release-key.swift new <key file>           makes a key, prints its public half for Updater-Info.plist
//   swift scripts/release-key.swift public <key file>        prints its public half again
//   swift scripts/release-key.swift sign <key file> <file>   signs a .sha256 file, writing <file>.sig
import CryptoKit
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func readKey(_ path: String) throws -> Curve25519.Signing.PrivateKey {
    let text = try String(contentsOfFile: path, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    guard let data = Data(base64Encoded: text),
          let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: data) else { fail("\(path) isn't a key") }
    return key
}

let arguments = Array(CommandLine.arguments.dropFirst())
switch (arguments.first, arguments.count) {
case ("new", 2):
    let key = Curve25519.Signing.PrivateKey()
    // Only for its owner to read, and never over a key that's there: installed copies trust that one alone.
    let file = open(arguments[1], O_WRONLY | O_CREAT | O_EXCL, 0o600)
    guard file >= 0 else { fail("Can't make \(arguments[1]): \(String(cString: strerror(errno)))") }
    try FileHandle(fileDescriptor: file).write(contentsOf: Data(key.rawRepresentation.base64EncodedString().utf8))
    print(key.publicKey.rawRepresentation.base64EncodedString())
case ("public", 2):
    try print(readKey(arguments[1]).publicKey.rawRepresentation.base64EncodedString())
case ("sign", 3):
    let signature = try readKey(arguments[1]).signature(for: Data(contentsOf: URL(filePath: arguments[2])))
    try Data((signature.base64EncodedString() + "\n").utf8).write(to: URL(filePath: arguments[2] + ".sig"))
default:
    fail("usage: release-key.swift new <key file> | public <key file> | sign <key file> <file>")
}
