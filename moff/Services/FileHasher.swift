import CryptoKit
import Foundation

/// 流式 SHA-256（HANDOFF §3.3 FileHasher）。
nonisolated enum FileHasher {
    /// 1 MiB 分块读取，返回十六进制摘要。
    @concurrent static func sha256(of url: URL) async throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
