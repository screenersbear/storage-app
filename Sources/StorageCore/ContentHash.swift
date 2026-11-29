import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// Reads files and boils their bytes down to a 128-bit fingerprint.
///
/// Two independent 64-bit FNV-1a hashes run side by side, so a chance
/// match between different files is practically impossible, with no
/// outside library needed.
public enum ContentHash {
    public struct Digest: Hashable, Sendable {
        public var high: UInt64
        public var low: UInt64
    }

    static let chunk = 1 << 20

    /// Hashes the first and last `sample` bytes plus the length. Cheap way
    /// to split files that only share a size.
    public static func sample(path: String, size: Int64, sample: Int = 16_384) -> Digest? {
        guard let file = open(path) else { return nil }
        defer { close(file) }
        var hasher = Hasher128()
        hasher.add(UInt64(bitPattern: size))
        var buffer = [UInt8](repeating: 0, count: sample)
        let head = read(file, into: &buffer, count: sample)
        guard head >= 0 else { return nil }
        hasher.add(buffer, count: head)
        if size > Int64(sample) {
            guard lseek(file, off_t(max(size - Int64(sample), Int64(sample))), SEEK_SET) >= 0 else { return nil }
            let tail = read(file, into: &buffer, count: sample)
            guard tail >= 0 else { return nil }
            hasher.add(buffer, count: tail)
        }
        return hasher.digest
    }

    /// Hashes the whole file. Returns nil if it can't be read or cancelled.
    public static func full(path: String, isCancelled: () -> Bool = { false }) -> Digest? {
        guard let file = open(path) else { return nil }
        defer { close(file) }
        var hasher = Hasher128()
        var buffer = [UInt8](repeating: 0, count: chunk)
        while true {
            if isCancelled() { return nil }
            let count = read(file, into: &buffer, count: chunk)
            if count < 0 { return nil }
            if count == 0 { break }
            hasher.add(buffer, count: count)
        }
        return hasher.digest
    }

    private static func open(_ path: String) -> Int32? {
        #if canImport(Darwin)
        let file = Darwin.open(path, O_RDONLY)
        #else
        let file = Glibc.open(path, O_RDONLY)
        #endif
        return file >= 0 ? file : nil
    }

    private static func read(_ file: Int32, into buffer: inout [UInt8], count: Int) -> Int {
        var total = 0
        while total < count {
            let got = buffer.withUnsafeMutableBytes { raw -> Int in
                #if canImport(Darwin)
                return Darwin.read(file, raw.baseAddress! + total, count - total)
                #else
                return Glibc.read(file, raw.baseAddress! + total, count - total)
                #endif
            }
            if got < 0 { return -1 }
            if got == 0 { break }
            total += got
        }
        return total
    }
}

/// Two FNV-1a 64 hashes with different starting points.
struct Hasher128 {
    private var a: UInt64 = 0xcbf2_9ce4_8422_2325
    private var b: UInt64 = 0x6c62_272e_07bb_0142
    private static let prime: UInt64 = 0x0000_0100_0000_01b3

    mutating func add(_ value: UInt64) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { raw in
            for byte in raw { mix(byte) }
        }
    }

    mutating func add(_ bytes: [UInt8], count: Int) {
        bytes.withUnsafeBufferPointer { buffer in
            var a = self.a, b = self.b
            for index in 0..<count {
                let byte = UInt64(buffer[index])
                a = (a ^ byte) &* Self.prime
                b = (b ^ (byte &+ 0x5b)) &* Self.prime
            }
            self.a = a; self.b = b
        }
    }

    private mutating func mix(_ byte: UInt8) {
        a = (a ^ UInt64(byte)) &* Self.prime
        b = (b ^ (UInt64(byte) &+ 0x5b)) &* Self.prime
    }

    var digest: ContentHash.Digest { ContentHash.Digest(high: a, low: b) }
}
