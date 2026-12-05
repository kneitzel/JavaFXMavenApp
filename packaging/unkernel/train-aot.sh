#!/usr/bin/env bash
set -euo pipefail

app_image=$1
app_name=$2
training=$3
mkdir -p "$training"

# The jpackage launcher derives the class path from its installed location.
# Train at the same absolute path used inside the browser guest.
if [[ -e /opt/app || -L /opt/app ]]; then
    echo 'Use a fresh AOT builder container with /opt/app available.' >&2
    exit 1
fi
mv -- "$app_image" /opt/app
display_pid=
app_pid=
cleanup() {
    if [[ -n $app_pid ]]; then kill "$app_pid" 2>/dev/null || true; fi
    if [[ -n $display_pid ]]; then kill "$display_pid" 2>/dev/null || true; fi
    mv -- /opt/app "$app_image"
}
trap cleanup EXIT

Xvfb -displayfd 8 -screen 0 1600x1000x24 -nolisten tcp -ac \
    8>"$training/display" >"$training/xvfb.log" 2>&1 &
display_pid=$!
for ((i = 0; i < 100; i++)); do
    [[ -s "$training/display" ]] && break
    kill -0 "$display_pid"
    sleep 0.1
done
if ! read -r display < "$training/display"; then
    cat "$training/xvfb.log" >&2
    exit 1
fi
export DISPLAY=":$display" GDK_BACKEND=x11

runtime=/opt/app/lib/runtime
"$runtime/bin/java" -Xshare:dump
test -s "$runtime/lib/server/classes.jsa"

mkfifo "$training/viewport"
exec {viewport_fd}<>"$training/viewport"
java_options=$(cat /opt/app/browser-java-options)
JAVA_TOOL_OPTIONS="$java_options -XX:AOTCacheOutput=$training/startup.aot -Xlog:aot=info" \
    "/opt/app/bin/$app_name" --browser-viewport=900x600 <&"$viewport_fd" \
    >"$training/hotspot.log" 2>&1 &
app_pid=$!

wait_for_size() {
    local expected=$1 geometry
    for ((attempt = 0; attempt < 150; attempt++)); do
        if geometry=$(xdotool getwindowgeometry "$window" 2>/dev/null) &&
            [[ $geometry == *"Geometry: $expected"* ]]; then
            return
        fi
        kill -0 "$app_pid" 2>/dev/null || break
        sleep 0.1
    done
    echo "Training window did not reach $expected." >&2
    tail -25 "$training/hotspot.log" >&2
    return 1
}

window=
for ((i = 0; i < 150; i++)); do
    if windows=$(xdotool search --onlyvisible --pid "$app_pid" 2>/dev/null); then
        window=${windows##*$'\n'}
        break
    fi
    kill -0 "$app_pid" 2>/dev/null || break
    sleep 0.1
done
if [[ -z $window ]]; then
    tail -25 "$training/hotspot.log" >&2
    exit 1
fi

wait_for_size 900x600
xdotool mousemove --window "$window" 75 82 click 1
printf '1200x720\n' >&"$viewport_fd"
wait_for_size 1200x720
printf '480x360\n' >&"$viewport_fd"
wait_for_size 480x360
# HotSpot handles SIGTERM as an orderly Java shutdown and assembles the cache.
kill -TERM "$app_pid"
exit_code=0
wait "$app_pid" || exit_code=$?
app_pid=
if [[ $exit_code != 0 && $exit_code != 143 || ! -s "$training/startup.aot" ]]; then
    tail -40 "$training/hotspot.log" >&2
    exit 1
fi
