#!/usr/bin/env bash
#
# loop-247 — segment streamer
#
# Pushes one video file to YouTube Live over RTMP as a single
# broadcast segment. A segment lasts at most SEGMENT_SECONDS
# (default two hours); when it ends, the workflow that launched
# this script starts the next segment.
#
# The caller provides:
#   YOUTUBE_STREAM_KEY   the stream key (held in the repo secrets)
#   VIDEO_FILE           the video to air (default: video.mp4)
#
set -u

fail() { echo "stream.sh: $*" >&2; exit 1; }

# ---- inputs -------------------------------------------------------------
KEY="${YOUTUBE_STREAM_KEY:-}"
VIDEO="${VIDEO_FILE:-video.mp4}"
CAP="${SEGMENT_SECONDS:-7200}"

[ -n "$KEY" ]   || fail "YOUTUBE_STREAM_KEY is not set"
[ -f "$VIDEO" ] || fail "video file not found: $VIDEO"

# ---- sanity gate ----------------------------------------------------------
# A wrong or truncated download must never reach the air, so the
# file's size and length are checked before a single frame is sent.
MIN_BYTES="${MIN_BYTES:-10000000}"
DUR_MIN="${DUR_MIN:-600}"
DUR_MAX="${DUR_MAX:-800}"

SIZE="$(stat -c %s "$VIDEO")"
[ "$SIZE" -ge "$MIN_BYTES" ] || fail "video too small: ${SIZE} bytes (want >= ${MIN_BYTES})"

DURATION="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$VIDEO" | cut -d. -f1)"
[ -n "$DURATION" ] || fail "ffprobe could not read a duration from $VIDEO"
if [ "$DURATION" -lt "$DUR_MIN" ] || [ "$DURATION" -gt "$DUR_MAX" ]; then
  fail "video duration ${DURATION}s is outside the expected ${DUR_MIN}-${DUR_MAX}s window"
fi

echo "gate passed: ${SIZE} bytes, ${DURATION}s long, segment cap ${CAP}s"

# ---- the push -------------------------------------------------------------
DEST="rtmp://a.rtmp.youtube.com/live2/${KEY}"
DEADLINE=$(( $(date +%s) + CAP ))

while [ "$(date +%s)" -lt "$DEADLINE" ]; do
  LEFT=$(( DEADLINE - $(date +%s) ))
  echo "connecting (segment time left: ${LEFT}s)"
  ffmpeg -hide_banner -loglevel warning \
    -re -stream_loop -1 -i "$VIDEO" \
    -vf "crop=608:1080,scale=1080:1920:flags=lanczos,fps=30,format=yuv420p" \
    -c:v libx264 -preset veryfast -b:v 6000k -maxrate 6000k -bufsize 12000k \
    -g 60 -keyint_min 60 -sc_threshold 0 \
    -c:a aac -b:a 128k -ar 44100 \
    -t "$LEFT" -f flv "$DEST"
  # A dropped connection is not the end of the segment: while
  # segment time remains, connect again — YouTube reattaches the
  # encoder to the same broadcast.
  if [ "$(date +%s)" -lt "$DEADLINE" ]; then
    sleep 5
  fi
done

echo "segment finished"
