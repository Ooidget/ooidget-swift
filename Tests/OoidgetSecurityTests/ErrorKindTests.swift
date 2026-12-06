import Testing

#if canImport(CLibSecret)
    import CLibSecret

    @Suite struct ErrorKindTests {
        private func kind(_ code: GIOErrorEnum) -> OoSecretError {
            let error = g_error_new_literal(g_io_error_quark(), gint(code.rawValue), "a test's")
            defer { g_error_free(error) }
            return oo_secret_error_kind(error)
        }

        @Test func aCallThatTimedOutIsNotADesktopWithNoKeychain() {
            #expect(kind(G_IO_ERROR_TIMED_OUT) == OO_SECRET_OTHER)
            #expect(kind(G_IO_ERROR_CANCELLED) == OO_SECRET_CANCELLED)
            #expect(kind(G_IO_ERROR_NOT_FOUND) == OO_SECRET_NO_SERVICE)
        }
    }
#endif
