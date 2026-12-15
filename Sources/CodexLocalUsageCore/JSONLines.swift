import Darwin
import Foundation

extension Data {
    /// Locate a JSONL record boundary without iterating Swift Data one byte at a time.
    public func firstLineFeed(from start: Index) -> Index? {
        guard start >= startIndex, start < endIndex else { return nil }
        return withUnsafeBytes { bytes -> Index? in
            guard let base = bytes.baseAddress else { return nil }
            let cursor = base.advanced(by: start - startIndex)
            guard let newline = memchr(cursor, 0x0A, endIndex - start) else { return nil }
            return start + cursor.distance(to: UnsafeRawPointer(newline))
        }
    }
}
