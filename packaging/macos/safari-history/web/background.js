browser.runtime.onMessage.addListener((message) => {
    if (message?.type !== "watch-history-request") return;
    return waitForStreamTube();
});

function waitForStreamTube() {
    return new Promise((resolve) => {
        let port;
        try {
            port = browser.runtime.connectNative("io.github.avaneesh-inamdar.StreamTube.SafariPrototype");
        } catch {
            resolve({ step: "native-port-open-failed" });
            return;
        }
        let finished = false;
        let rejectedChallenge = false;
        const timeout = setTimeout(() => finish(
            rejectedChallenge ? "challenge-rejected" : "challenge-timed-out"
        ), 6000);

        function finish(step, request) {
            if (finished) return;
            finished = true;
            clearTimeout(timeout);
            resolve({ step, request });
            port.disconnect();
        }

        port.onMessage.addListener((message) => {
            const payload = message?.userInfo ?? message;
            if (/^[1-9][0-9]{0,4}$/.test(payload?.port) && Number(payload.port) <= 65535
                    && /^[A-Za-z0-9_-]{43}$/.test(payload?.token)
                    && payload.purpose === "history-and-reactions") {
                finish("challenge-received", { port: payload.port, token: payload.token, purpose: payload.purpose });
            } else if (message?.name === "watch-history-request" || payload?.port != null) {
                rejectedChallenge = true;
            }
        });
        port.onDisconnect.addListener(() => finish("native-port-disconnected"));
        try {
            port.postMessage({ type: "ready-for-watch-history" });
        } catch {
            finish("native-port-post-failed");
        }
    });
}
