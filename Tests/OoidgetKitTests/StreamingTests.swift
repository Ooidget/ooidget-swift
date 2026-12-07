#if canImport(FoundationNetworking)
    import Foundation
    import FoundationNetworking
    import OoidgetCF
    import Testing

    @Suite struct StreamingTests {
        @Test func anAnswersLinesComeAsTheyAreSentAndBooleansAreToldFromNumbers() async throws {
            #expect(CFGetTypeID(NSNumber(value: true)) == CFBooleanGetTypeID())
            #expect(CFGetTypeID(NSNumber(value: 1)) != CFBooleanGetTypeID())
            let script = """
                import http.server, time
                class H(http.server.BaseHTTPRequestHandler):
                    def do_GET(self):
                        self.send_response(200)
                        self.send_header("Content-Type", "text/event-stream")
                        self.end_headers()
                        for i in range(3):
                            self.wfile.write(("data: %d\\r\\n" % i).encode()); self.wfile.flush(); time.sleep(0.05)
                        self.wfile.write(b"tail")
                    def log_message(self, *a): pass
                s = http.server.HTTPServer(("127.0.0.1", 0), H)
                print(s.server_address[1], flush=True)
                s.handle_request()
                """
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = ["python3", "-c", script]
            let output = Pipe()
            process.standardOutput = output
            process.standardInput = FileHandle.nullDevice
            try process.run()
            defer { if process.isRunning { process.terminate() } }
            let port = try #require(
                String(data: output.fileHandleForReading.availableData, encoding: .utf8).flatMap {
                    Int($0.trimmingCharacters(in: .whitespacesAndNewlines))
                })
            let (bytes, response) = try await URLSession.shared.bytes(
                for: URLRequest(url: URL(string: "http://127.0.0.1:\(port)/")!))
            #expect((response as? HTTPURLResponse)?.statusCode == 200)
            var lines: [String] = []
            for try await line in bytes.lines { lines.append(line) }
            #expect(lines == ["data: 0", "data: 1", "data: 2", "tail"])
        }
    }
#endif
