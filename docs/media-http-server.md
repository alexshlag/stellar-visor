# Media over a local HTTP server — handoff note

Status: **done.** Implemented as planned below: `src-tauri/src/media_server.rs` (axum on 127.0.0.1:0,
every request handed to `media::serve`), the `media_origin` command, the origin folded into `mediaReady`
in `src/js/native.js`, `http://127.0.0.1:*` in the CSP, `gst-libav` in `flake.nix`, and the misleading
message removed from `src/js/audio.js`. Verified: `cargo check`, `tools/check.mjs`, `tools/test.mjs` (231).
This note is kept as the record of the root cause and the decisions.

## The task

Music and film playback (audio and video) is broken in the installed Linux build. The
player shows a generic "install GStreamer plugins" style error, which is misleading.

## Root cause (established, do not re-derive)

- The plugins are present and work **outside** the app: `gst-launch-1.0 uridecodebin
  uri=file://…mp3 ! audioconvert ! filesink` reaches EOS and writes bytes. So this is
  **not** a missing-plugin problem. (`gst-libav` is indeed absent from `gstPlugins`,
  so `avdec_h264`/`avdec_aac`/`matroskadec` are missing — a real but secondary gap.)
- Inside the app, `GST_DEBUG=4` shows a single WebKit line
  `MediaPlayerPrivateGStreamer.cpp:1615:loadingFailed: … FormatError` with GStreamer
  core silent — the failure happens **before** GStreamer is initialised.
- The cause is WebKitGTK's `MediaPlayerPrivateGStreamer::load()` → `isProtocolAllowed(url)`.
  Its allow-list is `blob, data, file, http, https` (knob `WEBKIT_GST_ALLOWED_URI_PROTOCOLS`,
  default set, string present in `libwebkit2gtk-4.1.so.0.24.6`). The app serves media on
  the custom **`media://`** scheme, which is not on the list, so the player refuses it.
- Even forcing `WEBKIT_GST_ALLOWED_URI_PROTOCOLS=media` only gets past the check:
  `uridecodebin … "URI handler not implemented for media"` — GStreamer has no handler for
  a custom scheme. Dead end.
- The user-facing message comes from `src/js/audio.js:799` (`cantPlay(T, err)`) and is wrong.

## Chosen fix

Serve media over **local HTTP** on `127.0.0.1`. `http` is already on WebKit's allow-list and
GStreamer has native `http` support (`souphttpsrc`). This keeps everything the app relies on:
CORS → `crossOrigin`, canvas frame capture (`drawImage`/`toBlob`), Web Audio `decodeAudioData`,
Range streaming, and the per-run token. Reuses the existing `media.rs` logic.

Rejected alternatives (do not revisit): naive `file://` (fetch blocked, canvas tainted, token
lost, CSP lacks `file:`); VLC as a decoder (WebKitGTK's only media backend is GStreamer; no
maintained `gst-vlc` in nixpkgs; loses in-page UI, PNG capture, waveform).

## Decisions made (this session)

1. **axum**, not a hand-rolled server: `tokio 1.54.1` is already in the dependency tree
   (via tauri), and `hyper`/`tower` are present. `axum` is **not** yet in `Cargo.toml` — add it.
2. **Free port, never a conflict, never a crash:** bind to `127.0.0.1:0` so the OS assigns a
   free ephemeral port; read the real port back from the listener (`local_addr()`). This is the
   answer to "handle a random port collision": there is no fixed port to collide with.
3. **`media::serve` is reusable as-is.** `tauri::http` is `pub use http;` (tauri 2.12.7), so
   `tauri::http::Request<Vec<u8>>` **is** `http::Request<Vec<u8>>` — the same types axum/hyper
   use. The axum handler can build an `http::Request<Vec<u8>>` and call `media::serve(&req)`.
4. **CSP:** a host source *without* a port matches only the scheme's default port (so
   `http://media.localhost` will **not** match `http://media.localhost:8080`). The port
   wildcard `*` is valid and matches any port. → add `http://127.0.0.1:*` to `media-src`,
   `connect-src` and `img-src` in `tauri.conf.json`.

## Code landmarks (current state)

- `src-tauri/src/media.rs` — `serve(req: &Request<Vec<u8>>) -> Response<Vec<u8>>` already does
  the token check, Range parsing (`range()`), `content_type()`, `read_at()`, CORS against
  `ORIGINS` (`http://tauri.localhost`, `https://tauri.localhost`, `tauri://localhost`),
  `MAX_WHOLE`/`CHUNK`/`MAX_RANGE`. Also `token()` and the `media_token` command.
- `src-tauri/src/main.rs` — registers the `media` async URI-scheme protocol (~line 746) calling
  `media::serve`; `media_cors()` (~line 656) marks `media` CORS-enabled on Linux via webkit2gtk
  (that is for *fetch*/CORS, not the player's allow-list — it does not fix playback); the
  `invoke_handler` lists `media::media_token`.
- `src/js/native.js` — `MEDIA_BASE = /Windows/ ? 'http://media.localhost' : 'media://localhost'`
  (~line 24); `mediaTok` from `invoke('media_token')`; `mediaReady`;
  `mediaUrl: path => \`${MEDIA_BASE}/${mediaTok}/${encodeURIComponent(path)}\``.
- `tauri.conf.json` — CSP currently allows `media:` and `http://media.localhost`.

## Implementation plan (not started)

1. Add `axum` to `src-tauri/Cargo.toml`.
2. New module (e.g. `media_server.rs`): an axum server bound to `127.0.0.1:0`. The handler
   takes the axum request, builds `http::Request::from_parts(parts, Vec::new())` (GET/HEAD/OPTIONS
   carry no body; `serve` reads only path + headers), calls `media::serve`, and converts the
   `http::Response<Vec<u8>>` back into an axum response. Keep the chosen port.
3. Expose the origin to the frontend: a command (e.g. `media_origin`) returning the base URL per
   OS — Linux `http://127.0.0.1:<port>`, Windows `http://media.localhost`, macOS
   `media://localhost`. Fold it into `mediaReady` in `native.js` so `mediaUrl` uses it (this also
   removes the UA sniffing for `MEDIA_BASE`).
4. CSP: add `http://127.0.0.1:*` to `media-src`, `connect-src`, `img-src`.
5. Add `gst-libav` to `gstPlugins` in `flake.nix` (fills `avdec_*`, `matroskadec`) — do it
   regardless of the media path.
6. Fix the misleading message at `src/js/audio.js:799`.
7. Build and test empirically: playback, seeking (Range), PNG frame capture, waveform.
8. `nix develop -c node tools/check.mjs` and `…/tools/test.mjs`; update docs; commit; then the
   user runs `cd ~/.config/nixos && nh os switch -U stellar-visor`.

## Open risks to verify while implementing

- **Does WebKitGTK's CSP honour the `*` port wildcard?** Sources say browsers generally do;
  this is the riskiest assumption. If it does not, media fetches will be CSP-blocked and the
  design needs a fallback (e.g. a fixed port with an explicit CSP entry).
- axum ↔ `http` response conversion API (confirm at build time).
- That the page origin (`tauri://localhost`) sends an `Origin` header that `serve`'s `ORIGINS`
  accepts for cross-origin fetch/media from `127.0.0.1`.

## Context for resuming

- Repo `/home/andrew/projects/stellar-visor`; NixOS config `/home/andrew/.config/nixos`
  (flake input `stellar-visor = git+file:///home/andrew/projects/stellar-visor`).
- Nix builds use the **committed** state — commit before `nix build` sees a change.
- Current package `/nix/store/pjipd2akf6z5k73177sp604cj9plclb0-stellarvisor-2.2.0`; git at `65d251d`, tree clean.
- Test media: `/home/andrew/Загрузки/It-s only a matter of time.mp3`,
  `/home/andrew/Загрузки/i2v-vertical-stack.mp4`, `/home/andrew/.vot-local/models/voice_01.wav`.
- Avoid `pkill -f stellarvisor` (kills the agent's shell); use `pkill -f 'stellarvis[o]r$'`.
- Earlier tasks already closed: bare-HTML packaging fix (`a15321e`), desktop entry + hicolor
  icons (`65d251d`). Launcher-icon visibility is a separate, deferred dms-shell matter.