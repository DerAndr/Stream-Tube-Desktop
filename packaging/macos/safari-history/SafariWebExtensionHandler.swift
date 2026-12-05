import Foundation
import Network
import OSLog
import SafariServices

class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    private static let diagnostics = Bundle(for: SafariWebExtensionHandler.self)
        .object(forInfoDictionaryKey: "StreamTubeSafariHandoffDiagnostics") as? Bool == true
    private static let logger = Logger(subsystem: "StreamTube", category: "SafariHandoff")

    private static func trace(_ stage: StaticString) {
        if diagnostics {
            logger.notice("StreamTube Safari handoff: \(stage.description, privacy: .public)")
        }
    }

    func beginRequest(with context: NSExtensionContext) {
        guard let request = context.inputItems.first as? NSExtensionItem,
              let message = request.userInfo?[SFExtensionMessageKey] as? [String: Any] else {
            Self.trace("extension-message-missing")
            Self.finish(context, received: false)
            return
        }
        if message["type"] as? String == "ready-for-watch-history" && message["port"] == nil {
            Self.trace("extension-bootstrap-received")
            Self.finish(context, received: false)
            return
        }
        Self.trace("extension-handoff-received")
        guard let portString = message["port"] as? String,
              let port = NWEndpoint.Port(portString), port.rawValue > 0,
              let token = message["token"] as? String,
              token.utf8.count == 43,
              token.utf8.allSatisfy(Self.isTokenByte),
              let purpose = message["purpose"] as? String, purpose == "history-and-reactions",
              let cookies = message["cookies"] as? [[String: String]],
              cookies.count <= 20 else {
            Self.trace("extension-handoff-invalid")
            Self.finish(context, received: false)
            return
        }
        let body: [String: Any] = ["purpose": purpose, "cookies": cookies]
        guard let payload = try? JSONSerialization.data(withJSONObject: body),
              payload.count <= 16_384 else {
            Self.trace("extension-handoff-encoding-rejected")
            Self.finish(context, received: false)
            return
        }

        let connection = NWConnection(host: "127.0.0.1", port: port, using: .tcp)
        let queue = DispatchQueue(label: "streamtube.safari.handoff")
        var done = false
        let finish: (Bool) -> Void = { received in
            guard !done else { return }
            done = true
            connection.cancel()
            Self.finish(context, received: received)
        }
        queue.asyncAfter(deadline: .now() + 4) {
            guard !done else { return }
            Self.trace("extension-loopback-timed-out")
            finish(false)
        }
        connection.stateUpdateHandler = { state in
            switch state {
            case .ready:
                Self.trace("extension-loopback-ready")
                var packet = Data(token.utf8)
                packet.append(10)
                packet.append(payload)
                packet.append(10)
                connection.send(content: packet, completion: .contentProcessed { error in
                    guard error == nil else {
                        Self.trace("extension-loopback-send-failed")
                        finish(false)
                        return
                    }
                    connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { data, _, _, _ in
                        guard !done else { return }
                        let received = data == Data([1])
                        Self.trace(received ? "extension-loopback-acknowledged" : "extension-loopback-no-acknowledgement")
                        finish(received)
                    }
                })
            case .failed, .cancelled:
                guard !done else { return }
                Self.trace("extension-loopback-closed")
                finish(false)
            default:
                break
            }
        }
        connection.start(queue: queue)
    }

    private static func isTokenByte(_ byte: UInt8) -> Bool {
        (65...90).contains(byte) || (97...122).contains(byte) || (48...57).contains(byte) || byte == 45 || byte == 95
    }

    private static func finish(_ context: NSExtensionContext, received: Bool) {
        let response = NSExtensionItem()
        response.userInfo = [SFExtensionMessageKey: ["received": received]]
        context.completeRequest(returningItems: [response], completionHandler: nil)
    }
}
