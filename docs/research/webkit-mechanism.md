# Does the WebKitWebSrc mechanism hold in the shipped WebKit, and does it explain the non-determinism?

Research ticket: https://github.com/alexshlag/stellar-visor/issues/15
Map: https://github.com/alexshlag/stellar-visor/issues/13

## Question

Two questions were asked:

1. Does the mechanism hold in the WebKit versions actually shipped — nixpkgs
   `webkitgtk_4_1` **2.54.3** and the older WebKitGTK the AppImage bundles?
2. Does the mechanism explain the **non-determinism** — why some runs keep
   requesting 4 MiB chunks while every other run stops after one?

## Answer to question 1 — yes, with one significant correction

The core mechanism holds in both shipped versions:

- WebKitGTK fetches HTTP video through its own element **`WebKitWebSrc`**
  (`webkitwebsrc`), not `souphttpsrc`.
- The stream length comes from **`Content-Length`**, never from `Content-Range`
  (zero mentions of `Content-Range` in `WebKitWebSourceGStreamer.cpp`):
  `length = response.expectedContentLength(); if (length && requestedPosition && status == 206) length += requestedPosition; members->size = length;`
- `loadFinished()` sets `doesHaveEOS = true` unconditionally, and
  `webKitWebSrcCreate()` then returns `GST_FLOW_EOS`.

Confirmed in the **2.54** branch and the **2.50** branch. The AppImage bundles
WebKitGTK **2.50.4** (ubuntu-22.04); nixpkgs ships **2.54.3**.

**The correction.** The earlier research was based on WebKit `main`, whose
`stopLoaderIfNeeded` suspends on a **fixed** `HIGH_QUEUE_THRESHOLD` of 20 MiB — a
4 MiB chunk never trips it, so no suspend and no restart. The **2.54** branch has a
**reworked** `restartLoaderIfNeeded` / `stopLoaderIfNeeded` with **factor**
thresholds instead:

```c
#define SMALL_MEDIA_RESOURCE_MAX_SIZE 2 * 1024 * 1024   // never pause below 2 MiB
#define HIGH_QUEUE_FACTOR_THRESHOLD   0.02              // suspend above 2% of the resource
#define LOW_QUEUE_FACTOR_THRESHOLD    0.2               // resume below 20% of that
```

`stopLoaderIfNeeded` suspends when the adapter exceeds `size * 0.02`;
`restartLoaderIfNeeded` resumes when it drops below `size * 0.02 * 0.2`
(`size * 0.004`). Both are gated on `isSeekable` and `size > SMALL_MEDIA_RESOURCE_MAX_SIZE`.

This matters: with factor thresholds a 4 MiB chunk **can** trip the suspend
threshold. For the observed stall at `a = 15867904`, `size = 4 MiB + a = 20062208`,
so `size * 0.02 = 401244` bytes — the 4 MiB chunk exceeds it. The download **is**
suspended mid-chunk, and a restart is possible. The fixed-20 MiB reasoning does not
apply to the shipped version.

## Answer to question 2 — partially; the non-determinism is a race, not settled

The premature-EOS mechanism explains the **stall**. It does **not** by itself
explain the **non-determinism**.

With the 2.54 factor thresholds, the outcome depends on the **race between the
download and the consumption**:

- If the player consumes the adapter fast enough that it drops below
  `size * 0.004`, `restartLoaderIfNeeded` resumes and re-issues a Range request from
  `readPosition`. The player continues — this is the `/tmp/sv2.log` case.
- If the download is suspended and `loadFinished` fires before the restart,
  `doesHaveEOS` is set and `restartLoaderIfNeeded` returns early. No restart. The
  stream ends at the chunk boundary — the stall.

So the same server response can end in either outcome depending on timing. That is
a plausible account of the non-determinism, and it is consistent with the observed
stall offsets varying across runs.

**What is not settled.** Whether `resource->shutdown()` inside `stopLoaderIfNeeded`
triggers `loadFinished` (setting `doesHaveEOS` and blocking the restart) or merely
pauses the download (allowing the restart). The source read did not establish this,
and it decides which branch of the race the shipped version takes. Until it is
settled, the non-determinism has a candidate explanation, not a confirmed one.

## Consequence for the map

The mechanism is strong enough to justify the decisive experiment — remove the
`CHUNK` cap for open ranges and see whether the stall disappears. If it does, the
cap is confirmed as the cause regardless of how the race resolves. If it does not,
the race above is the thing to chase, and the fix decision must account for it.

The fix decision (ticket "The chosen fix") stays blocked until this is settled.

## Sources

- WebKit `WebKitWebSourceGStreamer.cpp`, branches `2.54` and `2.50`.
- nixpkgs `webkitgtk_4_1` 2.54.3; AppImage bundles WebKitGTK 2.50.4.
- Prior research: `/tmp/sv-research-webkit-range.md`.
- Observed logs: `/tmp/sv-gst2.log`, `/tmp/sv2.log`, `/tmp/sv-h3.log`, `/tmp/sv-h4.log`.