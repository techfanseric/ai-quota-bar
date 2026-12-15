import Foundation

/// Validate an oversized ignored record without materializing its strings or arrays.
/// Used only for the ambiguous last line (no linefeed): a complete record is valid,
/// while a partially written JSON value must still appear in the scan's diagnostics.
struct JSONRecordValidator {
    private let handle: FileHandle
    private var remaining: Int
    private var buffer = Data()
    private var index = 0
    private enum Invalid: Error { case syntax }

    init(handle: FileHandle, length: Int) {
        self.handle = handle
        remaining = length
    }

    mutating func isComplete() throws -> Bool {
        do {
            try space()
            try value(depth: 0)
            try space()
            return try peek() == nil
        } catch Invalid.syntax { return false }
    }

    private mutating func peek() throws -> UInt8? {
        if index == buffer.count {
            guard remaining > 0 else { return nil }
            guard let data = try handle.read(upToCount: min(remaining, 65536)), !data.isEmpty
                else { throw CocoaError(.fileReadUnknown) }
            remaining -= data.count
            buffer = data
            index = 0
        }
        return buffer[index]
    }

    private mutating func take() throws -> UInt8 {
        guard let byte = try peek() else { throw Invalid.syntax }
        index += 1
        return byte
    }

    private mutating func accept(_ byte: UInt8) throws -> Bool {
        guard try peek() == byte else { return false }
        index += 1
        return true
    }

    private mutating func expect(_ byte: UInt8) throws {
        guard try accept(byte) else { throw Invalid.syntax }
    }

    private mutating func space() throws {
        while let byte = try peek(), byte == 0x20 || byte == 0x0D || byte == 0x0A || byte == 0x09 { index += 1 }
    }

    private mutating func value(depth: Int) throws {
        guard depth < 512, let byte = try peek() else { throw Invalid.syntax }
        switch byte {
        case 0x7B, 0x5B: // object or array
            index += 1
            let object = byte == 0x7B
            let close: UInt8 = object ? 0x7D : 0x5D
            try space()
            if try accept(close) { return }
            while true {
                if object {
                    try string()
                    try space()
                    try expect(0x3A)
                    try space()
                }
                try value(depth: depth + 1)
                try space()
                if try accept(close) { return }
                try expect(0x2C)
                try space()
                // JSONSerialization also permits trailing commas.
                if try accept(close) { return }
            }
        case 0x22: try string()
        case 0x74: for byte in "true".utf8 { try expect(byte) }
        case 0x66: for byte in "false".utf8 { try expect(byte) }
        case 0x6E: for byte in "null".utf8 { try expect(byte) }
        default: try number()
        }
    }

    private mutating func digits() throws {
        guard let byte = try peek(), (48...57).contains(byte) else { throw Invalid.syntax }
        repeat { index += 1 } while try peek().map { (48...57).contains($0) } == true
    }

    private mutating func number() throws {
        _ = try accept(45)
        if try !accept(48) { try digits() }
        if try accept(46) { try digits() }
        if try accept(101) || accept(69) {
            if try !accept(43) { _ = try accept(45) }
            try digits()
        }
    }

    private mutating func string() throws {
        try expect(0x22)
        while true {
            switch try take() {
            case 0x22: return
            case 0x5C:
                switch try take() {
                case 0x22, 0x5C, 0x2F, 0x62, 0x66, 0x6E, 0x72, 0x74: break
                case 0x75:
                    let scalar = try hexQuad()
                    if (0xD800...0xDBFF).contains(scalar) {
                        try expect(0x5C)
                        try expect(0x75)
                        guard (0xDC00...0xDFFF).contains(try hexQuad()) else { throw Invalid.syntax }
                    } else if (0xDC00...0xDFFF).contains(scalar) { throw Invalid.syntax }
                default: throw Invalid.syntax
                }
            case 0x20...0x7F: break
            case let byte where (0xC2...0xF4).contains(byte):
                let count = byte < 0xE0 ? 1 : (byte < 0xF0 ? 2 : 3)
                for i in 0..<count {
                    let tail = try take()
                    guard (0x80...0xBF).contains(tail) else { throw Invalid.syntax }
                    if i == 0, (byte == 0xE0 && tail < 0xA0) || (byte == 0xED && tail >= 0xA0)
                        || (byte == 0xF0 && tail < 0x90) || (byte == 0xF4 && tail > 0x8F) { throw Invalid.syntax }
                }
            default: throw Invalid.syntax
            }
        }
    }

    private mutating func hexQuad() throws -> Int {
        var value = 0
        for _ in 0..<4 {
            let byte = try take()
            switch byte {
            case 48...57: value = value * 16 + Int(byte) - 48
            case 65...70: value = value * 16 + Int(byte) - 55
            case 97...102: value = value * 16 + Int(byte) - 87
            default: throw Invalid.syntax
            }
        }
        return value
    }
}
