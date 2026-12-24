// The key Echium's releases are signed with (Ed25519): its private half says a release is the developer's own, which an
// ad-hoc signature can't. Whoever has it can put any program on every Echium user's Mac, so it stays off GitHub.
//   swift scripts/release-key.swift new <key file>           makes a key, prints its public half for Updater-Info.plist
//   swift scripts/release-key.swift sign <key file> <file>   signs a .sha256 file, writing <file>.sig
import CryptoKit
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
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
case ("sign", 3):
    let text = try String(contentsOfFile: arguments[1], encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    guard let data = Data(base64Encoded: text),
          let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: data) else {
        fail("\(arguments[1]) isn't a key")
    }
    let signature = try key.signature(for: Data(contentsOf: URL(filePath: arguments[2])))
    try Data((signature.base64EncodedString() + "\n").utf8).write(to: URL(filePath: arguments[2] + ".sig"))
default:
    fail("usage: release-key.swift new <key file> | sign <key file> <file>")
}
