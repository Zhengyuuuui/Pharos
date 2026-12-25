import Foundation
import IOKit

/// Minimal client for Apple's System Management Controller (fans, temperatures).
///
/// Not public Apple API: the struct layout and key names come from the open
/// research in agoodkind/macos-smc-fan (MIT) and ThermalForge (MIT). Reads work
/// for any user; writes are refused unless the process runs as root, which is
/// why only the `pharos-fand` helper calls `write`.
public final class SMCClient {
    private let connection: io_connect_t

    public init?() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var conn: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, 0, &conn) == KERN_SUCCESS else { return nil }
        connection = conn
    }

    deinit { IOServiceClose(connection) }

    public struct Value: Equatable, Sendable {
        public let type: String
        public let bytes: [UInt8]

        public init(type: String, bytes: [UInt8]) {
            self.type = type
            self.bytes = bytes
        }
    }

    public func read(_ key: String) -> Value? {
        guard let info = keyInfo(key) else { return nil }
        var input = SMCParam()
        input.key = SMCCodec.fourCC(key)
        input.keyInfo.dataSize = info.size
        input.data8 = SMCParam.Command.readBytes
        if let out = callWithRetry(input) {
            return Value(type: SMCCodec.string(info.type), bytes: Array(out.byteArray.prefix(Int(info.size))))
        }
        return nil
    }

    /// Returns false when the firmware rejects the write (not root, key locked, wrong size).
    @discardableResult
    public func write(_ key: String, _ bytes: [UInt8]) -> Bool {
        guard let info = keyInfo(key) else { return false }
        var input = SMCParam()
        input.key = SMCCodec.fourCC(key)
        input.keyInfo.dataSize = info.size
        input.data8 = SMCParam.Command.writeBytes
        input.setBytes(bytes)
        return callWithRetry(input) != nil
    }

    /// Encodes `value` using the key's declared SMC type (`flt ` vs `fpe2` etc.) before writing.
    @discardableResult
    public func writeFloat(_ key: String, _ value: Float) -> Bool {
        guard let info = keyInfo(key) else { return false }
        let type = SMCCodec.string(info.type)
        guard let encoded = SMCCodec.encode(value, type: type, size: Int(info.size)) else { return false }
        var input = SMCParam()
        input.key = SMCCodec.fourCC(key)
        input.keyInfo.dataSize = info.size
        input.data8 = SMCParam.Command.writeBytes
        input.setBytes(encoded)
        return callWithRetry(input) != nil
    }

    public func exists(_ key: String) -> Bool { keyInfo(key) != nil }

    public func keyCount() -> Int {
        guard let v = read("#KEY"), v.bytes.count >= 4 else { return 0 }
        return Int(v.bytes.prefix(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) })
    }

    public func key(at index: Int) -> String? {
        var input = SMCParam()
        input.data8 = SMCParam.Command.keyAtIndex
        input.data32 = UInt32(index)
        guard let out = callWithRetry(input) else { return nil }
        return SMCCodec.string(out.key)
    }

    public func readFloat(_ key: String) -> Float? { read(key).flatMap(SMCCodec.float) }
    public func readUInt8(_ key: String) -> UInt8? { read(key)?.bytes.first }
    public func readUInt16(_ key: String) -> UInt16? {
        guard let bytes = read(key)?.bytes, bytes.count >= 2 else { return nil }
        return (UInt16(bytes[0]) << 8) | UInt16(bytes[1])
    }

    public func readInt(_ key: String) -> Int? {
        guard let v = read(key) else { return nil }
        return SMCCodec.int(v)
    }

    // MARK: - Private

    private func keyInfo(_ key: String) -> (size: UInt32, type: UInt32)? {
        guard key.utf8.count == 4 else { return nil }
        var input = SMCParam()
        input.key = SMCCodec.fourCC(key)
        input.data8 = SMCParam.Command.keyInfo
        guard let out = callWithRetry(input), out.keyInfo.dataSize > 0 else { return nil }
        return (out.keyInfo.dataSize, out.keyInfo.dataType)
    }

    private func callWithRetry(_ input: SMCParam) -> SMCParam? {
        if let out = call(input) {
            if out.result == 0 { return out }
            // `0x84` (`kSMCKeyNotFound`) is permanent for absent keys; skip retry sleep.
            if out.result == 0x84 { return nil }
        }
        usleep(2000)
        guard let retry = call(input), retry.result == 0 else { return nil }
        return retry
    }

    private func call(_ input: SMCParam) -> SMCParam? {
        var input = input
        var output = SMCParam()
        var size = MemoryLayout<SMCParam>.stride
        let r = IOConnectCallStructMethod(connection, 2, &input, MemoryLayout<SMCParam>.stride, &output, &size)
        return r == KERN_SUCCESS ? output : nil
    }
}

/// Value encodings used by SMC keys. Pure, unit-tested.
public enum SMCCodec {
    public static func fourCC(_ s: String) -> UInt32 { s.utf8.reduce(0) { ($0 << 8) | UInt32($1) } }

    public static func string(_ code: UInt32) -> String {
        String(decoding: [24, 16, 8, 0].map { UInt8((code >> $0) & 0xFF) }, as: UTF8.self)
    }

    /// Apple Silicon / T2 `flt `: 4-byte little-endian IEEE 754.
    public static func float(_ bytes: [UInt8]) -> Float? {
        guard bytes.count == 4 else { return nil }
        let raw = UInt32(bytes[0]) | UInt32(bytes[1]) << 8 | UInt32(bytes[2]) << 16 | UInt32(bytes[3]) << 24
        return Float(bitPattern: raw)
    }

    public static func float(_ v: SMCClient.Value) -> Float? {
        switch v.type {
        case "flt ": return float(v.bytes)
        case "ioft": return ioft(v.bytes)
        case "ui8 ": return v.bytes.first.map(Float.init)
        case "ui16":
            guard v.bytes.count >= 2 else { return nil }
            return Float((UInt16(v.bytes[0]) << 8) | UInt16(v.bytes[1]))
        case "ui32":
            guard v.bytes.count >= 4 else { return nil }
            let raw = (UInt32(v.bytes[0]) << 24) | (UInt32(v.bytes[1]) << 16) | (UInt32(v.bytes[2]) << 8) | UInt32(v.bytes[3])
            return Float(raw)
        case "si8 ":
            guard let b = v.bytes.first else { return nil }
            return Float(Int8(bitPattern: b))
        case "si16":
            guard v.bytes.count >= 2 else { return nil }
            let raw = (UInt16(v.bytes[0]) << 8) | UInt16(v.bytes[1])
            return Float(Int16(bitPattern: raw))
        default:
            if let fracBits = fixedPointFracBits(v.type, prefix: "sp") {
                return signedFixedPoint(v.bytes, fracBits: fracBits)
            }
            if let fracBits = fixedPointFracBits(v.type, prefix: "fp") {
                return unsignedFixedPoint(v.bytes, fracBits: fracBits)
            }
            return nil
        }
    }

    public static func int(_ v: SMCClient.Value) -> Int? {
        switch v.type {
        case "ui8 ":
            return v.bytes.first.map(Int.init)
        case "ui16":
            guard v.bytes.count >= 2 else { return nil }
            return Int((UInt16(v.bytes[0]) << 8) | UInt16(v.bytes[1]))
        case "ui32":
            guard v.bytes.count >= 4 else { return nil }
            let raw = (UInt32(v.bytes[0]) << 24) | (UInt32(v.bytes[1]) << 16) | (UInt32(v.bytes[2]) << 8) | UInt32(v.bytes[3])
            return Int(raw)
        case "si8 ":
            return v.bytes.first.map { Int(Int8(bitPattern: $0)) }
        case "si16":
            guard v.bytes.count >= 2 else { return nil }
            let raw = (UInt16(v.bytes[0]) << 8) | UInt16(v.bytes[1])
            return Int(Int16(bitPattern: raw))
        default:
            if v.bytes.count == 1 { return Int(v.bytes[0]) }
            if v.bytes.count == 2 { return Int((UInt16(v.bytes[0]) << 8) | UInt16(v.bytes[1])) }
            return nil
        }
    }

    /// `sp78`: big-endian signed 7.8 fixed point (primary Intel temperature format).
    public static func sp78(_ bytes: [UInt8]) -> Float? {
        signedFixedPoint(bytes, fracBits: 8)
    }

    /// `fpe2`: big-endian 14.2 unsigned fixed point (Intel fan speeds).
    public static func fpe2(_ bytes: [UInt8]) -> Float? {
        unsignedFixedPoint(bytes, fracBits: 2)
    }

    /// `ioft`: little-endian 16.16 fixed point in the first 4 of 8 bytes (M5 GPU sensors).
    public static func ioft(_ bytes: [UInt8]) -> Float? {
        guard bytes.count >= 4 else { return nil }
        let raw = UInt32(bytes[0]) | UInt32(bytes[1]) << 8 | UInt32(bytes[2]) << 16 | UInt32(bytes[3]) << 24
        return Float(raw >> 16) + Float(raw & 0xFFFF) / 65536
    }

    public static func signedFixedPoint(_ bytes: [UInt8], fracBits: Int) -> Float? {
        guard bytes.count >= 2, (0...15).contains(fracBits) else { return nil }
        let raw = Int16(bitPattern: (UInt16(bytes[0]) << 8) | UInt16(bytes[1]))
        return Float(raw) / Float(1 << fracBits)
    }

    public static func unsignedFixedPoint(_ bytes: [UInt8], fracBits: Int) -> Float? {
        guard bytes.count >= 2, (0...15).contains(fracBits) else { return nil }
        let raw = (UInt16(bytes[0]) << 8) | UInt16(bytes[1])
        return Float(raw) / Float(1 << fracBits)
    }

    public static func encode(_ value: Float, type: String, size: Int = 4) -> [UInt8]? {
        if type == "flt ", size == 4 {
            return bytes(value)
        }
        if let fracBits = fixedPointFracBits(type, prefix: "fp"), size >= 2 {
            let scaled = UInt16(clamping: Int((max(0, value) * Float(1 << fracBits)).rounded()))
            return [UInt8(scaled >> 8), UInt8(scaled & 0xFF)]
        }
        if let fracBits = fixedPointFracBits(type, prefix: "sp"), size >= 2 {
            let scaled = Int16(clamping: Int((value * Float(1 << fracBits)).rounded()))
            let raw = UInt16(bitPattern: scaled)
            return [UInt8(raw >> 8), UInt8(raw & 0xFF)]
        }
        return nil
    }

    public static func bytes(_ value: Float) -> [UInt8] {
        let raw = value.bitPattern
        return [0, 8, 16, 24].map { UInt8((raw >> $0) & 0xFF) }
    }

    private static func fixedPointFracBits(_ type: String, prefix: String) -> Int? {
        guard type.count == 4, type.hasPrefix(prefix), let last = type.last else { return nil }
        return Int(String(last), radix: 16)
    }
}

/// The 80-byte struct the AppleSMC user client expects (selector 2).
struct SMCParam {
    enum Command {
        static let readBytes: UInt8 = 5
        static let writeBytes: UInt8 = 6
        static let keyAtIndex: UInt8 = 8
        static let keyInfo: UInt8 = 9
    }

    struct Version { var major: UInt8 = 0, minor: UInt8 = 0, build: UInt8 = 0, reserved: UInt8 = 0; var release: UInt16 = 0 }
    struct PLimit { var version: UInt16 = 0, length: UInt16 = 0; var cpu: UInt32 = 0, gpu: UInt32 = 0, mem: UInt32 = 0 }
    struct KeyInfo { var dataSize: UInt32 = 0, dataType: UInt32 = 0; var dataAttributes: UInt8 = 0 }
    typealias Bytes = (UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                       UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                       UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                       UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8)

    var key: UInt32 = 0
    var version = Version()
    var pLimit = PLimit()
    var keyInfo = KeyInfo()
    var padding: UInt16 = 0
    var result: UInt8 = 0
    var status: UInt8 = 0
    var data8: UInt8 = 0
    var data32: UInt32 = 0
    var bytes: Bytes = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
                        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)

    /// Borrowed view of the tuple; no manual allocation.
    var byteArray: [UInt8] { withUnsafeBytes(of: bytes) { Array($0) } }

    mutating func setBytes(_ values: [UInt8]) {
        withUnsafeMutableBytes(of: &bytes) { buf in
            for (i, b) in values.prefix(buf.count).enumerated() { buf[i] = b }
        }
    }
}
