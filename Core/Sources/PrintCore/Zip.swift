import Foundation
import Compression

// A small reader for zip files (a .3mf is one). Only what the app needs: list the entries and read the small ones.
// iOS has no zip reader of its own. Stored and deflated entries are read; anything else is skipped.

public struct ZipFile {
    public struct Entry: Equatable {
        public let name: String
        let method: Int
        let packed: Int
        let size: Int
        let offset: Int
    }
    public enum Problem: Error { case notAZip }

    private let data: Data
    public let entries: [Entry]

    public init(_ data: Data) throws {
        self.data = data
        let n = data.count
        guard n >= 22 else { throw Problem.notAZip }
        func u16(_ at: Int) -> Int { at + 2 <= n ? Int(data[data.startIndex + at]) | Int(data[data.startIndex + at + 1]) << 8 : 0 }
        func u32(_ at: Int) -> Int { u16(at) | u16(at + 2) << 16 }
        func u64(_ at: Int) -> Int { let hi = u32(at + 4); return hi > 0x7FFF_FFFF ? -1 : u32(at) | hi << 32 }
        // The end record sits at the very end, before at most 65 535 bytes of comment.
        var end = -1
        var i = n - 22
        let stop = max(0, n - 22 - 65_535)
        while i >= stop { if u32(i) == 0x0605_4b50 { end = i; break }; i -= 1 }
        guard end >= 0 else { throw Problem.notAZip }
        var count = u16(end + 10), dirOffset = u32(end + 16)
        if count == 0xFFFF || dirOffset == 0xFFFF_FFFF {
            // A very large file: the real figures are in the 64-bit end record, found through its locator.
            guard end >= 20, u32(end - 20) == 0x0706_4b50 else { throw Problem.notAZip }
            let at = u64(end - 20 + 8)
            guard at >= 0, at + 56 <= n, u32(at) == 0x0606_4b50 else { throw Problem.notAZip }
            count = u64(at + 32); dirOffset = u64(at + 48)
            guard count >= 0, dirOffset >= 0 else { throw Problem.notAZip }
        }
        var list: [Entry] = []
        var p = dirOffset
        for _ in 0..<count {
            guard p >= 0, p + 46 <= n, u32(p) == 0x0201_4b50 else { throw Problem.notAZip }
            let nameLen = u16(p + 28), extraLen = u16(p + 30), commentLen = u16(p + 32)
            guard p + 46 + nameLen + extraLen + commentLen <= n else { throw Problem.notAZip }
            let nameBytes = data.subdata(in: data.startIndex + p + 46 ..< data.startIndex + p + 46 + nameLen)
            let name = String(data: nameBytes, encoding: .utf8) ?? String(decoding: nameBytes, as: UTF8.self)
            let packed = u32(p + 20), size = u32(p + 24), offset = u32(p + 42)
            // Entries with 64-bit sizes are the huge model files: listed, never read.
            let big = packed == 0xFFFF_FFFF || size == 0xFFFF_FFFF || offset == 0xFFFF_FFFF
            list.append(Entry(name: name, method: big ? -1 : u16(p + 10), packed: packed, size: size, offset: offset))
            p += 46 + nameLen + extraLen + commentLen
        }
        entries = list
    }

    public func has(_ name: String) -> Bool { entries.contains { $0.name == name } }

    /// The bytes of one entry; nil when it is not there, too large (over `limit`), damaged, or packed in a way
    /// this reader does not know.
    public func read(_ name: String, limit: Int = 8_000_000) -> Data? {
        guard let e = entries.first(where: { $0.name == name }), e.method == 0 || e.method == 8, e.size <= limit, e.packed <= limit else { return nil }
        let n = data.count
        func u16(_ at: Int) -> Int { Int(data[data.startIndex + at]) | Int(data[data.startIndex + at + 1]) << 8 }
        guard e.offset + 30 <= n, u16(e.offset) == 0x4b50, u16(e.offset + 2) == 0x0403 else { return nil }
        let start = e.offset + 30 + u16(e.offset + 26) + u16(e.offset + 28)
        guard start + e.packed <= n else { return nil }
        let packed = data.subdata(in: data.startIndex + start ..< data.startIndex + start + e.packed)
        if e.method == 0 { return packed.count == e.size ? packed : nil }
        if e.size == 0 { return Data() }
        var out = Data(count: e.size)
        let written = out.withUnsafeMutableBytes { dst -> Int in
            packed.withUnsafeBytes { src -> Int in
                guard let d = dst.bindMemory(to: UInt8.self).baseAddress, let s = src.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(d, e.size, s, packed.count, nil, COMPRESSION_ZLIB)
            }
        }
        return written == e.size ? out : nil
    }
}
