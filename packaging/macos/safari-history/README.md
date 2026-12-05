# Safari watch-history prototype

Build the prototype from the repository root on Apple Silicon with Xcode and the
[macOS build dependencies](../../../README.md#macos-local-build). Node.js is
needed to run the extension tests.

```bash
STREAMTUBE_SAFARI_PROTOTYPE=1 RUSTUP_TOOLCHAIN=1.100.0 bash packaging/macos/build-app.sh
node --test packaging/macos/safari-history/connect.test.cjs
```

The build produces a separately identified **Stream Tube Safari Prototype.app**
with an embedded Safari extension. Its default data directory is
`~/Library/Application Support/StreamTube Safari Prototype`. Set
`STREAMTUBE_SAFARI_SIGNING_IDENTITY` to a development signing identity to use it
for both bundles. With the default local ad hoc signing, Safari requires its
documented developer approval before it will load the extension.
[Running a Safari web extension](https://developer.apple.com/documentation/safariservices/running-your-safari-web-extension)

For the signed 1.0.2 download, see [the notarised installation and test
results](#verified-notarised-102-build-on-safari-273).

1. Open the prototype, then enable **Stream Tube Watch History** in Safari.
2. In Stream Tube, select **Connect** next to **YouTube watch history and
   comment reactions** under **Settings → General**.
   Choose **Use Safari** if the dialog also shows a Chromium browser.
3. In the YouTube tab, sign in and open **Stream Tube Watch History** from
   the Safari toolbar. Grant access to YouTube when Safari asks, then reopen the
   extension if needed and choose **Connect YouTube**.
4. Return to Stream Tube and check that Settings shows **Connected as**. Play a
   video in the native player with watch history enabled. Let it play for at
   least 30 seconds, then close the player and note the position.
5. In the same signed-in account, confirm the video appears in YouTube history.
   Open it from history and verify the position near where playback stopped.

The extension requests access to `www.youtube.com`. After you choose to connect,
it sends the YouTube session cookies from the active Safari profile to Stream
Tube over a one-time loopback connection tied to the open dialog. Stream Tube
uses one connection for playback reporting and comment reactions. It keeps the
session in memory until you disconnect or quit. Reconnect after restarting the
prototype. The device-code sign-in for recommendations and subscriptions is optional.

## If Safari does not list the extension

In Safari on the Mac or VM running Stream Tube, check **Settings → Developer →
Allow unsigned extensions**. If the Developer tab is missing, enable
**Show features for web developers** in **Settings → Advanced**. Keep Safari
running while you troubleshoot because quitting resets the unsigned-extension
setting. [Apple’s Safari extension testing guide](https://developer.apple.com/documentation/safariservices/running-your-safari-web-extension)

If the checkbox is already selected and the extension is missing, verify the app
bundle and refresh the registration of its embedded extension. Replace the example
path with the path to the copy you opened.

```sh
app="/path/to/Stream Tube Safari Prototype.app"
extension="$app/Contents/PlugIns/Stream Tube Safari History Extension.appex"
codesign --verify --deep --strict "$app" && pluginkit -a "$extension"
```

Close and reopen Safari Settings without quitting Safari, then select
**Extensions** again. Once **Stream Tube Watch History** appears, enable it and
continue with **Connect** in Stream Tube.

## Like or dislike comments

1. Open a video’s comments in Stream Tube. If the browser account is still
   disconnected, choose **Connect to react to comments** to open the same
   connection dialog as in Settings.
2. Choose **Reload comments** and use the comment’s like or dislike button.
   Click the selected button again to clear your reaction.
3. Choose **Reload comments** again to fetch the saved reaction from YouTube.

Voting and reloading happen in Stream Tube. Use **Disconnect** in **Settings →
General** to stop sharing the session for both watch history and reactions.

In the Apple Silicon 1.0.0 foreground test, the like and dislike each survived
**Reload comments** on Blender Studio’s [Sprite Fright](https://www.youtube.com/watch?v=_cMxraX_5RE).
The test reaction was cleared and a final reload confirmed the comment was unrated.

## Build a test copy alongside older prototypes

Set `STREAMTUBE_SAFARI_TEST_ID` to a label for this copy. Use 1–32 lowercase
ASCII letters, digits or hyphens, with a letter or digit at each end. The label
also enables Safari packaging.

```bash
STREAMTUBE_SAFARI_TEST_ID=resume-check RUSTUP_TOOLCHAIN=1.100.0 \
  bash packaging/macos/build-app.sh "$HOME/Downloads/StreamTube-builds"
```

Open the printed **Stream Tube Safari Test (resume-check).app** path and enable
**Stream Tube Watch History (resume-check)** in Safari for the profile you use
for YouTube. Start **Connect** in that app, then use the extension with the
same label on the YouTube tab and approve access when Safari asks.

Each label gets its own app and extension identifiers, URL scheme and data
directory. This example uses
`~/Library/Application Support/StreamTube Safari Test (resume-check)`. Use a
different label for each copy you want to keep available side by side. If you
rebuild with the same label, replace the previous copy with that label so
Safari has one app bundle for that extension identifier.

## Diagnose a Safari connection

Enable handoff diagnostics in a separate test build.

```bash
STREAMTUBE_SAFARI_TEST_ID=safari-handoff-check STREAMTUBE_SAFARI_HANDOFF_DIAGNOSTICS=1 \
  RUSTUP_TOOLCHAIN=1.100.0 bash packaging/macos/build-app.sh
```

Start **Connect** in the labelled app, then use the extension with the same
label in your signed-in YouTube tab. The popup adds a row of diagnostic stages.
After the attempt, read the matching app and extension events from macOS.

```bash
log show --last 5m --style compact \
  --predicate 'eventMessage BEGINSWITH "StreamTube Safari handoff:"'
```

The popup records whether Safari opened the native port, received the challenge
and acknowledged the native handoff. The macOS log records SafariServices
dispatch results, whether the native extension reached the local app, and
whether YouTube verified the session. A successful SafariServices dispatch
records acceptance by the API. `challenge-received` records receipt in the
extension, and `app-youtube-connected` records end-to-end success. Diagnostics
record fixed stage names and, for a rejected SafariServices dispatch, a
recognised error domain or `other` with its numeric code. They exclude cookies,
tokens, account and profile details, addresses, URLs and raw error messages.
Standard builds leave handoff diagnostics off.

### Verified on Safari 27.3

On 29 November 2026, the GitHub-built `1dde18b` prototype failed to connect
after Safari 27.3 launched its verified extension. Safari logged that the native
extension connection was invalidated. The cause of that invalidation remains
unresolved.

On the same Mac, both `safari-273-handoff` and `safari-273-trace` connected
using their matching extensions alongside the existing prototypes. The second
test recorded `app-dispatch-accepted`, `extension-handoff-received`,
`app-loopback-acknowledged` and `app-youtube-connected`, confirming the
native handoff and YouTube verification.

## GitHub Actions and release packaging

The [macOS workflow](../../../.github/workflows/macos.yml) builds the standard
Apple Silicon ZIP and a separate `StreamTube-<version>-macos-arm64-Safari-Test.zip`.
Before uploading the Safari ZIP, the workflow extracts it and verifies the
extension, both Apple Silicon executables, the MIT licence and the nested code
signature. The Safari ZIP is ad hoc signed and requires the Safari testing setup
described above.

The release workflow on the macOS branch collects both ZIPs for the draft. If
the maintainer tags releases from `main` while the port remains on
`community/macos-apple-silicon`, the main release workflow can call the macOS
workflow and pass the full SHA of the matching macOS source commit. Set
`expected_version` from the release's tag check so a mismatched port fails before
packaging. Add the macOS job to the draft job's dependencies so both ZIPs are
included in the release checksums and provenance.

```yaml
  macos:
    needs: check
    uses: Avaneesh-Inamdar/Stream-Tube-Desktop/.github/workflows/macos.yml@MACOS_COMMIT_SHA
    with:
      source_ref: MACOS_COMMIT_SHA
      expected_version: ${{ needs.check.outputs.version }}
```

Replace both instances of `MACOS_COMMIT_SHA` with the commit that includes this
workflow and the matching port. When the release tag contains the macOS port
itself, the relative workflow call needs neither a separate ref nor a version
override.

## Playback diagnostics

Quit the running prototype and launch it with diagnostics enabled. Replace the
app path with the path printed by the build script.

```bash
open -a "/path/to/Stream Tube Safari Prototype.app" \
  --env STREAMTUBE_WATCH_HISTORY_DIAGNOSTICS=1 --stderr /path/to/streamtube-watch.log
```

Lines beginning with `Watch history:` show the timing and state fields sent
in each playback and watch-time request, alongside the HTTP status. A report
with `final=1` marks the end of playback. `http=unavailable` means no HTTP
response was received. The diagnostic lines exclude request URLs, headers,
session identifiers and video IDs. HTTP success confirms receipt of the request.

To check shutdown reporting, repeat the playback test once using **Quit Stream
Tube** from the app menu and once by closing the main window. Compare the final
report's `cmt` field with the saved playback position. On normal exit, Stream
Tube gives queued reports up to three seconds to finish. Check the video directly
in YouTube History to verify the resume position there.

## Verified quit and resume

On Apple Silicon, the Safari prototype at [commit `1302fee`](https://github.com/wwessex/Stream-Tube-Desktop/commit/1302fee903c4aecc07076b6bf55645344118c709)
played [CHARGE](https://www.youtube.com/watch?v=UXqq0ZvbOnk) from the beginning.
**Quit Stream Tube** saved the position and sent the final watch-time report.

| Check | Observed result |
| --- | --- |
| Saved position on quit | 57.208 seconds |
| Final watch-time report | `cmt=57.208`, `final=1`, HTTP `204` |
| Opened directly from YouTube Watch History in Safari | YouTube opened the video with `t=57s`, and playback advanced from `0:57` to `0:59`. |

The preceding periodic report was at `0:40`. The History entry resumed at the
final quit position to the whole second.

## Verified main-window close and resume

On Apple Silicon, the Safari prototype built from the fork’s `main` at
[commit `6b88ee4`](https://github.com/wwessex/Stream-Tube-Desktop/commit/6b88ee46e9e6b84a2e575d18795cbb8bc9e8b3fd)
played [Coffee Run](https://www.youtube.com/watch?v=PVGeM40dABA) from the beginning.
Selecting **Close Window** from the main window’s native controls saved the
position, sent the final watch-time report and exited Stream Tube.

| Check | Observed result |
| --- | --- |
| Saved position when the main window closed | 35.041 seconds |
| Final watch-time report | `cmt=35.041`, `final=1`, HTTP `204` |
| Opened directly from YouTube Watch History in Safari | YouTube opened the video with `t=35s`, and playback advanced from `0:35` to `0:37`. |

The preceding periodic report was at `0:25`. The History entry resumed at the
final position to the whole second.

## Verified last-window close with `resume-check`

On Apple Silicon, the 0.7.5-alpha build packaged with
`STREAMTUBE_SAFARI_TEST_ID=resume-check` connected through **Stream Tube Watch
History (resume-check)** alongside the older Safari prototypes. The test played
*Sintel* from the beginning and closed the last window during playback.
[Sintel – Open Movie by Blender Foundation](https://www.youtube.com/watch?v=eRsGyueVLvQ)

| Check | Observed result |
| --- | --- |
| Position saved when the last window closed | 42.042 seconds |
| Final watch-time report | `cmt=42.042`, `final=1`, HTTP `204` |
| Opened directly from YouTube Watch History in Safari | Safari opened the video with `t=42s`. Playback resumed at `0:42` and advanced to `0:44`. |

## Verified last-window close from PR #243

On Apple Silicon, the opt-in build from
[PR #243](https://github.com/Avaneesh-Inamdar/Stream-Tube-Desktop/pull/243) at
commit `9975d9a` connected through **Stream Tube Watch History (pr243-resume-check)**.
The test played [Sprite Fright](https://www.youtube.com/watch?v=_cMxraX_5RE) from
the beginning and used **⌘W** to close the last Stream Tube window during playback.

| Check | Observed result |
| --- | --- |
| Position saved when the last window closed | 43.208 seconds, confirmed in Stream Tube’s local history |
| Final watch-time report | `cmt=43.208`, `final=1`, HTTP `204` |
| Opened directly from YouTube Watch History in Safari | Safari opened the video with `t=43s`. Playback resumed at `0:43` and advanced to `0:46`. |

The preceding periodic report was at `0:40`. Safari resumed at the final close position to the whole second.

## Verified 1.0.2 first launch on macOS Tahoe

The locally built `StreamTube-1.0.2-macos-arm64-Safari-Test.zip` was extracted
in a clean Apple Silicon Tart guest running macOS Tahoe 26.6.2 and Safari 26.6.2.
The tested archive had SHA-256
`c73c26808798a05498ebaa9886d8dd52e398fc3abd3e5a615d1aa7e7dadcd4ec`.

| Check | Observed result |
| --- | --- |
| First launch | The extracted app and extension passed strict signature verification. Stream Tube opened to its Home feed from a fresh profile. |
| Homebrew mpv playback | Stream Tube loaded `libmpv` from Homebrew’s `mpv 0.42.0` installation. *Big Buck Bunny* rendered at 1080p, mpv reported stereo CoreAudio output, and Stream Tube saved `1:20` in its local history. |
| Live Safari connection | Safari initially omitted the registered extension with **Allow unsigned extensions** selected. After refreshing registration for the existing bundle and reopening Safari Settings, the extension appeared. The signed-in Safari session connected and Stream Tube showed **Connected as** under **YouTube watch history and comment reactions**. |

## Verified 1.0.2 last-window close on macOS Tahoe

In the same Tahoe guest, the extracted 1.0.2 app was relaunched with watch-history
diagnostics and reconnected to the signed-in Safari session. The test played a
video from the beginning, then used **⌘W** to close the last Stream Tube window
during playback. [Cosmos Laundromat – First Cycle](https://www.youtube.com/watch?v=wgcfwWw7Mj4)

| Check | Observed result |
| --- | --- |
| Position saved when the last window closed | 51.042 seconds in Stream Tube’s local history. The app exited after the close. |
| Final watch-time report | `cmt=50.875`, `final=1`, HTTP `204`. |
| Opened directly from YouTube Watch History in Safari | The History link specified `t=50s`. The first readable clock on the original open was `0:58`. On reload of that same link, the first readable clock was `0:51` and playback advanced to `0:52`. |

The preceding periodic report was at `0:45`. The History link requested the
whole-second position of the final report.

## Verified GitHub-built Safari extension on macOS Tahoe

The Safari test ZIP for commit `e8c51cf` was tested in an Apple Silicon Tart
guest running macOS Tahoe 26.6.2 and Safari 26.6.2. The downloaded archive had
SHA-256 `b16ec84c43755390ff98abe1ea12a5bc9da6423cc5795395296a106eb6dda99c`.
[PR #323 macOS workflow run](https://github.com/Avaneesh-Inamdar/Stream-Tube-Desktop/actions/runs/46209430177)

Safari’s Extensions list was empty after **Allow unsigned extensions** was
enabled. After [refreshing registration](#if-safari-does-not-list-the-extension)
with `pluginkit -a` for the installed bundle and reopening Safari Settings,
Safari listed **Stream Tube Watch History** as enabled.

On the signed-in YouTube tab, **Connect YouTube** reported **Session sent**.
Stream Tube showed **Connected as** under **YouTube watch history and comment
reactions**, and the running extension’s executable matched the one in the
downloaded ZIP.

## Verified notarised 1.0.2 build on Safari 27.3

The fork’s Apple Silicon release includes a **Developer ID Application**-signed
app and Safari extension. The app has a stapled Apple notarisation ticket, and
the ZIP includes the MIT licence. The ZIP is the build used for the tests below.
[Download and installation instructions](https://github.com/wwessex/Stream-Tube-Desktop/releases/tag/macos-safari-1.0.2)

On 1 December 2026, the notarised `StreamTube-1.0.2-macos-arm64-Safari-Notarised.zip`
was tested in an isolated Apple Silicon guest running macOS 27.3 (`26C5047e`)
and Safari 27.3. The same extracted **Stream Tube Safari Test (macos-102)**
bundle was moved to `/Applications` using Finder and reopened there. Gatekeeper
accepted it with `source=Notarized Developer ID`, both signatures verified, and
both signing hashes matched the originals from the ZIP. Playback used Homebrew
`mpv` 0.42.0. The extension’s macOS 12.0 deployment target describes its binary
metadata. The notarised app’s playback and Safari connection were verified on
the guest configuration above.

The app and the extension Safari launched during the retry ran from these
paths in the installed bundle.

```text
/Applications/Stream Tube Safari Test (macos-102).app/Contents/MacOS/streamtube
/Applications/Stream Tube Safari Test (macos-102).app/Contents/PlugIns/Stream Tube Safari History Extension.appex/Contents/MacOS/Stream Tube Safari History Extension
```

With **Allow unsigned extensions** off, **Connect YouTube** in **Stream Tube
Watch History (macos-102)** completed the handoff from the signed-in YouTube
tab. Stream Tube showed **Connected as** under **YouTube watch history and
comment reactions**.

### Verified Safari restart and reconnection

In the same guest, **Stream Tube Watch History (macos-102)** stayed enabled
after a full Safari quit and relaunch. **Allow unsigned extensions** was off
before and after the restart. The process log confirmed that the relaunched
Safari started a new extension process from the same notarised bundle in
`/Applications`.

The test disconnected the previous browser session in Stream Tube, started a
fresh **Connect**, and selected **Connect YouTube** in the relaunched Safari.
Stream Tube showed **Connected as** again under **YouTube watch history and
comment reactions**.

### Verified last-window close and resume

With the Safari connection active and **Allow unsigned extensions** off, the
notarised build played Blender Studio’s *Agent 327: Operation Barbershop* in the
same guest. Closing the last Stream Tube window during playback saved the
position and exited the app.

| Check | Observed result |
| --- | --- |
| Position saved on close | 73.000 seconds (`1:13`) in Stream Tube’s local history after the app exited. |
| First open from YouTube Watch History | The link specified [`t=72s`](https://www.youtube.com/watch?v=mN0zPOpADL4&t=72s), one second before the locally saved position. |
| Player reading after reloading that link | Playback had advanced to `1:16` when paused. |

An accidental seek while revealing the controls on the first open prompted the
reload.

### Verified final report with watch-history diagnostics

In the same macOS 27.3 guest, the notarised build was launched with
`STREAMTUBE_WATCH_HISTORY_DIAGNOSTICS=1` and played Blender Studio’s *WING IT!*
with no prior local history entry for that video. Closing the last Stream Tube
window during playback saved the position at **50.167 seconds**. The final
watch-time report (`final=1`) carried the same position, and YouTube returned
**HTTP 204**.

Opening the video directly from YouTube Watch History in Safari used
[`t=50s`](https://www.youtube.com/watch?v=u9lj-c29dxI&t=50s). The player resumed
at **0:50**, within 0.167 seconds of the saved position.
