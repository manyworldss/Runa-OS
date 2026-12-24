#!/bin/zsh
# Takes the pictures for GitHub in the simulator, with the made-up week (App/PictureWeek.swift).
#   zsh Tools/Pictures/take.sh <simulator id> <folder for the pictures> [name…]
# With names, only those: `today-slate-light`, `week`, `voice`…
phone=$1; out=$2; shift 2
wanted=("$@")
mkdir -p $out
bar() { xcrun simctl status_bar $phone override --time "$1" --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3 }

# picture <name> <seconds to wait> <arguments…>
picture() {
  name=$1; pause=$2; shift 2
  if (( ${#wanted} )) && ! (( ${wanted[(Ie)$name]} )); then return; fi
  xcrun simctl launch --terminate-running-process $phone com.runaOS.Runa -RunaPictures YES -lastNeedAt none \
    -dismissals none -dismissedInsights none "$@" > /dev/null
  sleep $pause
  # The opening mark is a small file; anything Runa draws is a big one. On a busy Mac, wait.
  for again in 1 2 3 4 5; do
    xcrun simctl io $phone screenshot $out/$name.png > /dev/null 2>&1
    if (( $(stat -f %z $out/$name.png) > 200000 )); then break; fi
    sleep 2
  done
  echo "$name"
}

bar "9:41"
for look in slate tide grove ember midnight; do
  for light in light dark; do
    picture today-$look-$light 4 -RunaLook $look -appearance $light
  done
done
picture list 4 -RunaLook slate -appearance light -RunaOpen bottom
picture week 4 -RunaLook slate -appearance light -RunaOpen week
picture runway 6 -RunaLook slate -appearance light -RunaOpen runway
picture listening 8 -RunaLook slate -appearance light -RunaOpen voice \
  -RunaSay "I need to pick up the dry cleaning tomorrow, call mom on Sunday, and book a haircut"
picture voice 26 -RunaLook slate -appearance light -RunaOpen voice \
  -RunaSay "I need to pick up the dry cleaning tomorrow, call mom on Sunday, and book a haircut"
# Leaves the test phone in the theme it came with.
xcrun simctl launch --terminate-running-process $phone com.runaOS.Runa -RunaQuiet YES -RunaLook slate > /dev/null
