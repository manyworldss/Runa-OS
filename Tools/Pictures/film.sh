#!/bin/zsh
# Films a tap-through in the simulator:  zsh film.sh <simulator id> <folder> <test> <name>
phone=$1; out=$2; walk=$3; name=$4
mkdir -p $out
xcrun simctl status_bar $phone override --time "9:41" --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl io $phone recordVideo --codec h264 --force $out/$name.mov > /dev/null 2>&1 &
filming=$!
zsh ${0:A:h}/../../Testing/Walk/walk.sh $phone $walk
kill -INT $filming
wait $filming
ls -la $out/$name.mov
