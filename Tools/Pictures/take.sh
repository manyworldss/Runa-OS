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
  # The opening mark is the same picture every time. On a busy Mac, wait until it's gone.
  sleep 1
  xcrun simctl io $phone screenshot $out/.opening.png > /dev/null 2>&1
  sleep $pause
  for again in 1 2 3 4 5 6; do
    xcrun simctl io $phone screenshot $out/$name.png > /dev/null 2>&1
    if ! cmp -s $out/$name.png $out/.opening.png; then break; fi
    sleep 2
  done
  # Drawn only just now, so let it settle.
  if (( again > 1 )); then sleep 2; xcrun simctl io $phone screenshot $out/$name.png > /dev/null 2>&1; fi
  echo "$name"
}

bar "9:41"
for look in slate tide grove ember midnight; do
  for light in light dark; do
    picture today-$look-$light 3 -RunaLook $look -appearance $light
  done
done
picture list 3 -RunaLook slate -appearance light -RunaOpen bottom
picture week 3 -RunaLook slate -appearance light -RunaOpen week
picture runway 5 -RunaLook slate -appearance light -RunaOpen runway
picture listening 7 -RunaLook slate -appearance light -RunaOpen voice \
  -RunaSay "I need to pick up the dry cleaning tomorrow, call mom on Sunday, and book a haircut"
picture voice 25 -RunaLook slate -appearance light -RunaOpen voice \
  -RunaSay "I need to pick up the dry cleaning tomorrow, call mom on Sunday, and book a haircut"
picture week-dark 3 -RunaLook slate -appearance dark -RunaOpen week
picture voice-dark 25 -RunaLook slate -appearance dark -RunaOpen voice \
  -RunaSay "I need to pick up the dry cleaning tomorrow, call mom on Sunday, and book a haircut"
# The other themes' Week, to-dos and voice panel: to look at after a change, not for GitHub.
# Only when named (`week-tide`, `list-midnight-light`, `listening-ember`…).
if (( ${#wanted} )); then
  for look in slate tide grove ember midnight; do
    picture week-$look 6 -RunaLook $look -appearance dark -RunaOpen week
    picture list-$look 3 -RunaLook $look -appearance dark -RunaOpen bottom
    picture list-$look-light 3 -RunaLook $look -appearance light -RunaOpen bottom
    picture listening-$look 7 -RunaLook $look -appearance dark -RunaOpen voice \
      -RunaSay "I need to pick up the dry cleaning tomorrow, call mom on Sunday, and book a haircut"
  done
fi
# Leaves the test phone in the theme it came with.
xcrun simctl launch --terminate-running-process $phone com.runaOS.Runa -RunaQuiet YES -RunaLook slate > /dev/null
