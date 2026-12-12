# Ticket: video playback on Linux/NixOS

Status: **open** — the green fill is fixed (see Fix); the stall reproduced on
2026-12-12 and H2 is ruled out (see Results). H3 has since been run and H4 is
refuted (see Results); the way to a fix is now charted as a map:
**[Wayfinder: the video stall — find the cause and the fix](https://github.com/alexshlag/stellar-visor/issues/13)**.
That map is the canonical artifact from here; this file is the record of the
diagnosis sessions and the facts they established.
Created 2026-12-12 from the diagnosis session of 2026-12-11
(`2026-12-11T23-11-48`, transcript in the session log). The session gathered
facts but ended before a fix; the loop it fell into is recorded in the global
`~/.agents/AGENTS.md` (diagnosis: converge by acting).

## Symptoms (user report, 2026-12-11)

- Video opens: size and duration are detected, audio plays.
- The picture is a solid green fill.
- Playback stops at ~0:11 (first run) and ~0:21 (second run) — non-deterministic.
- Test file: `/home/andrew/Загрузки/123.mp4` (H.264 Main, 720x1280@60fps, yuv420p,
  ~3 Mbit/s, 135 s, 53 MB).

## Facts established by the diagnosis session

- System: WebKitGTK 2.54.3, GStreamer 1.28.9, NVIDIA RTX 4060 Ti, Wayland (niri).
- The media HTTP server answers the first range request (4 MiB chunk) and then the
  player stops requesting — the stall is visible server-side in the request log.
- The stall offset differs between runs (15986688 vs 5402624) and matches no MP4
  chunk boundary (stco tables checked).
- The decoder in use is **openh264dec**, not `avdec_h264`, although the flake ships
  `gst-libav`. "Failed to look up frame ref" warnings come from openh264dec.
- Request/token logging instrumentation exists in `src-tauri/src/media_server.rs`
  (uncommitted at the time of writing).

## Hypotheses — verify each separately

One hypothesis, one experiment, one conclusion. Do not mix them in a single run.

- **H1 — green screen is the DMA-BUF renderer on NVIDIA.**
  Experiment: run the app with `WEBKIT_DISABLE_DMABUF_RENDERER=1`.
  Confirmed if the green fill disappears. (Known WebKitGTK+NVIDIA issue; web search
  in the diagnosis session supports it.)

- **H2 — wrong decoder is selected (openh264dec over avdec_h264).**
  Experiment: `gst-inspect-1.0` decoder ranks inside the same environment the app
  runs in (nix shell vs system GStreamer); check which plugins the packaged binary
  actually loads.
  Confirmed if avdec_h264 is present but outranked or absent from the app's path.

- **H3 — the stall is player-side, not server-side.**
  Experiment: serve the same file with the instrumented server and drive it with
  `curl` range requests; compare against the player's request pattern.
  Confirmed if curl gets the full file while the player stops after one chunk.

- **H4 — the stall offset comes from WebKit's download buffer, not the MP4 layout.**
  Experiment: re-test with a file whose moov is at the front (faststart); observe
  whether the offset pattern changes.
  Confirmed if the offset tracks the buffer, not the chunk table.

## Suggested order

H1 first (cheapest, one environment variable, addresses the most visible symptom).
Then H2 (decoder selection is a packaging question with a clear answer). H3 and H4
only if H1/H2 do not explain the stall.

## Results

- **H1 — CONFIRMED (2026-12-12).** With `WEBKIT_DISABLE_DMABUF_RENDERER=1` the green
  fill disappears (measured: 46% green-dominant pixels in the central crop without the
  variable, 0% with it; screenshots `/tmp/sv-baseline.png` vs `/tmp/sv-h1.png` from the
  loop `/tmp/sv-h1-loop.sh`). In the same run playback also completed to the end
  (2:15 / 2:15), so the stall did not recur — one clean run, not yet proof for the stall.
- **H2 — NOT CONFIRMED (2026-12-12).** The packaged app selects `avdec_h264`, not
  `openh264dec`. Evidence: the installed binary (locked rev `eb60eed`) run with
  `GST_DEBUG=decodebin:6` shows decodebin trying both factories and connecting
  `avdec_h264-0` (rank 256, primary, from gst-libav), which reaches PLAYING;
  `openh264dec` (rank 64, marginal, from gst-plugins-bad) is tried once as a
  candidate only. The earlier observation of openh264dec does not reproduce in the
  current build — the decoder is not the cause of the stall.
- **The stall reproduced (2026-12-12).** In the same run the player read the moov at
  the file end, requested one 4 MiB chunk (`bytes=15867904-`), then stopped
  requesting; EOS at ~41 s of a 135 s file, the decoder was torn down, and the app
  exited on its own. The stall offset differs again (15867904, against 15986688 /
  5402624 / 18264331 in earlier runs) — non-deterministic, as recorded above. QOS
  messages during the short playback show dropped buffers and 30–90 ms jitter.
- **H3 — RUN (2026-12-12, session `2026-12-12T05-32-44`).** `curl` against the live
  server fetched the whole file (`resp 200 len 53761910`) and all 13 open-range
  chunks (`/tmp/sv-h3.log`), while the player stopped after one. The session's
  conclusion — "the stall is player-side, the server is not at fault" — was too
  fast: `curl` re-requests, the player does not. The server's answer is legal but
  the client reads it as the end of the stream.
- **H4 — REFUTED (2026-12-12).** The faststart copy `/tmp/sv-test-fs.mp4` (moov moved
  to the front) also stalls, at offset 18693387 (`/tmp/sv-h4.log`). The moov's
  position is not the cause.
- **The mechanism (research, 2026-12-12).** WebKitGTK fetches HTTP video through its
  own `WebKitWebSrc`, which takes the stream length from `Content-Length`, never from
  `Content-Range`, and sets `doesHaveEOS` unconditionally when the chunk completes.
  With the `CHUNK` cap the player computes `Content-Length + a` — the end of the
  *chunk* — and ends the stream there. `15867904 + 4194304 = 20062208` bytes ≈ 50 s of
  135 s, against the observed EOS at ~41 s. Whether this explains the non-determinism
  is the open question (map ticket "Does the WebKitWebSrc mechanism hold in the
  shipped WebKit, and does it explain the non-determinism?").

## Fix

- **Applied (2026-12-12):** `main.rs` sets `WEBKIT_DISABLE_DMABUF_RENDERER=1` on Linux
  only when `/proc/driver/nvidia/version` exists (the NVIDIA driver), and never overrides
  a value the person set. Windows and other Linux systems keep the default path.
- Regression run without the variable: green fill 0%, playback completed 2:15 / 2:15
  (`/tmp/sv-fix.png`, `/tmp/sv-fix-late.png`). The stall did not recur in this run either;
  one clean run, not yet proof for the stall.

## Current state

- Request/token logging is committed (90ddae2).
- The green-fill fix is committed; the video defect is closed for the green fill.
- H2 ruled out (2026-12-12): the packaged app uses `avdec_h264`.
- H3 run and H4 refuted (2026-12-12, see Results). The stall remains open.
- The way forward is charted: **[Wayfinder: the video stall — find the cause and the
  fix](https://github.com/alexshlag/stellar-visor/issues/13)** is the canonical
  artifact; its tickets carry the remaining decisions.
