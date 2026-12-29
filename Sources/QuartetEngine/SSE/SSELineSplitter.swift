import Foundation

/// Byte-level line splitter for SSE transports.
///
/// We deliberately do NOT use `URLSession.AsyncBytes.lines` because it drops
/// blank lines — and SSE dispatches events on blank lines. Buffering raw bytes
/// until a line ending also keeps multi-byte UTF-8 sequences intact across chunk
/// boundaries.
public struct SSELineSplitter: Sendable {
    private var buffer: [UInt8] = []

    private var previousWasCR = false

    public init() {}

    /// Dispatch on CR or LF, consuming the LF of a CRLF pair only once.
    public mutating func feed(_ byte: UInt8) -> String? {
        let followsCR = previousWasCR
        previousWasCR = byte == 0x0D
        if followsCR && byte == 0x0A { return nil }
        if previousWasCR || byte == 0x0A {
            defer { buffer.removeAll(keepingCapacity: true) }
            return String(decoding: buffer, as: UTF8.self)
        }
        buffer.append(byte)
        return nil
    }

    /// Any unterminated trailing bytes when the transport ends.
    /// A non-nil remainder on a supposedly-finished stream is a truncation signal.
    public mutating func flushRemainder() -> String? {
        previousWasCR = false
        guard !buffer.isEmpty else { return nil }
        defer { buffer.removeAll(keepingCapacity: true) }
        return String(decoding: buffer, as: UTF8.self)
    }
}
