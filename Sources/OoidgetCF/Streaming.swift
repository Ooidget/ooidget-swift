// swift-format-ignore-file: AlwaysUseLowerCamelCase

// A request's answer as it arrives (`URLSession.bytes(for:)`), which Foundation off Apple's systems does not have: a new
// session of the same configuration carries it, and asks the first session's delegate about redirections.
@_exported public import Foundation

#if canImport(FoundationNetworking)
    @_exported public import FoundationNetworking

    private final class StreamingDelegate: NSObject, URLSessionDataDelegate, @unchecked Sendable {
        let original: (any URLSessionDelegate)?
        let chunks: AsyncThrowingStream<Data, Error>.Continuation
        var answer: CheckedContinuation<URLResponse, Error>?
        init(original: (any URLSessionDelegate)?, chunks: AsyncThrowingStream<Data, Error>.Continuation) {
            self.original = original
            self.chunks = chunks
        }
        func urlSession(
            _ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
            completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
        ) {
            answer?.resume(returning: response)
            answer = nil
            completionHandler(.allow)
        }
        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
            chunks.yield(data)
        }
        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
            if let error {
                answer?.resume(throwing: error)
                answer = nil
                chunks.finish(throwing: error)
            } else {
                answer?.resume(throwing: URLError(.badServerResponse))
                answer = nil
                chunks.finish()
            }
        }
        func urlSession(
            _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
        ) {
            if let judge = original as? URLSessionTaskDelegate {
                judge.urlSession(
                    session, task: task, willPerformHTTPRedirection: response, newRequest: request,
                    completionHandler: completionHandler)
            } else {
                completionHandler(request)
            }
        }
    }

    extension URLSession {
        /// The bytes of an answer, as they come.
        public struct AsyncBytes: AsyncSequence, Sendable {
            public typealias Element = UInt8
            let chunks: AsyncThrowingStream<Data, Error>

            public struct AsyncIterator: AsyncIteratorProtocol {
                var source: AsyncThrowingStream<Data, Error>.AsyncIterator
                var current = Data()
                var at = 0
                public mutating func next() async throws -> UInt8? {
                    while at >= current.count {
                        guard let more = try await source.next() else { return nil }
                        current = more
                        at = 0
                    }
                    defer { at += 1 }
                    return current[current.startIndex + at]
                }
            }
            public func makeAsyncIterator() -> AsyncIterator { AsyncIterator(source: chunks.makeAsyncIterator()) }

            /// The answer's lines, each as it ends.
            public var lines: AsyncThrowingStream<String, Error> {
                let chunks = chunks
                return AsyncThrowingStream { continuation in
                    let task = Task {
                        var pending = Data()
                        do {
                            for try await chunk in chunks {
                                pending.append(chunk)
                                while let end = pending.firstIndex(of: 10) {
                                    var line = pending[pending.startIndex..<end]
                                    if line.last == 13 { line = line.dropLast() }
                                    continuation.yield(String(decoding: line, as: UTF8.self))
                                    pending = Data(pending[(end + 1)...])
                                }
                            }
                            if !pending.isEmpty { continuation.yield(String(decoding: pending, as: UTF8.self)) }
                            continuation.finish()
                        } catch { continuation.finish(throwing: error) }
                    }
                    continuation.onTermination = { _ in task.cancel() }
                }
            }
        }

        public func bytes(for request: URLRequest) async throws -> (AsyncBytes, URLResponse) {
            var source: AsyncThrowingStream<Data, Error>.Continuation!
            let chunks = AsyncThrowingStream<Data, Error> { source = $0 }
            let delegate = StreamingDelegate(original: self.delegate, chunks: source)
            let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
            let task = session.dataTask(with: request)
            source.onTermination = { _ in
                task.cancel()
                session.finishTasksAndInvalidate()
            }
            let response: URLResponse = try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { (answer: CheckedContinuation<URLResponse, Error>) in
                    delegate.answer = answer
                    task.resume()
                }
            } onCancel: {
                task.cancel()
            }
            return (AsyncBytes(chunks: chunks), response)
        }
    }
#endif

// MARK: Core Foundation's type ids, of what bridges to its types

public typealias CFTypeID = UInt

/// What kind of object: a number made of a Bool and a number have different ids, as Core Foundation's.
public func CFGetTypeID(_ object: AnyObject) -> CFTypeID {
    if let number = object as? NSNumber {
        return number === NSNumber(value: true) || number === NSNumber(value: false)
            || String(cString: number.objCType) == "c"
            ? CFBooleanGetTypeID() : 22
    }
    if object is NSString { return 7 }
    if object is NSArray { return 19 }
    if object is NSDictionary { return 18 }
    if object is NSData { return 20 }
    return 1
}
public func CFBooleanGetTypeID() -> CFTypeID { 21 }
