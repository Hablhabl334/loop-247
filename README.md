# loop-247

A self-running live channel. One video, aired as an endless chain of
live broadcast segments on YouTube, driven entirely by GitHub Actions
and a single stream key. No server, no API project, nothing to babysit.

## How it works

- The video lives in this repo's **assets** release, split into parts
  (`part-aa`, `part-ab`, ...) because a release asset has a size limit
  and a git file would be far too big.
- The **live-segment** workflow downloads the parts, joins them back
  into `video.mp4`, and runs `scripts/stream.sh`.
- `stream.sh` first checks the file (size and duration), then encodes
  it to a vertical 1080x1920 stream and pushes it over RTMP to
  YouTube. One run airs one segment of at most **two hours**.
- When a run ends, its last step starts the next run, so segments
  chain back to back. The **chain-watchdog** workflow looks in every
  30 minutes and restarts the chain if a hand-over was ever missed.

## The one secret

The workflow reads the stream key from the repo secret
`YOUTUBE_STREAM_KEY`. The channel owner puts it there by hand
(Settings → Secrets and variables → Actions). Nothing else is
configured anywhere: no OAuth, no API keys, no tokens in the code.

## Starting and stopping

- **Start:** Actions → live-segment → Run workflow.
- **Stop for real:** cancel the running run AND disable both
  workflows. Cancelling alone is not a stop — the run's last step
  hands over to a successor. Ending the broadcast in YouTube Studio
  is not a stop either: the encoder keeps feeding until its run is
  cancelled.

## The Studio side

The code only pushes the picture. Everything YouTube-side — the
title, the tags, the pinned comment, the poll, DVR off — follows the
per-birth ritual written in `STUDIO-SETUP.md`. The short version:
broadcasts are born instantly (never scheduled), public at birth,
and set up after they are live.
