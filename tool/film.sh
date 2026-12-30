#!/bin/bash
# Films a tap or a screen of the simulator and lays out its frames.
#   tool/film.sh DEVICE OUT.mov SECONDS
xcrun simctl io "$1" recordVideo --codec h264 --force "$2" >/dev/null 2>&1 &
pid=$!
sleep "$3"
kill -INT $pid
wait $pid 2>/dev/null
exit 0
