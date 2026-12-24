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
  xcrun simctl io $phone screenshot $out/$name.png > /dev/null 2>&1
  echo "$name"
}

bar "9:41"
for look in slate tide grove ember midnight; do
  for light in light dark; do
    picture today-$look-$light 5 -RunaLook $look -appearance $light
  done
done
picture list 5 -RunaLook slate -appearance light -RunaOpen bottom
picture week 5 -RunaLook slate -appearance light -RunaOpen week
picture runway 9 -RunaLook slate -appearance light -RunaOpen runway
picture listening 8 -RunaLook slate -appearance light -RunaOpen voice \
  -RunaSay "I need to pick up the dry cleaning tomorrow, call mom on Sunday, and book a dentist appointment"
picture voice 26 -RunaLook slate -appearance light -RunaOpen voice \
  -RunaSay "I need to pick up the dry cleaning tomorrow, call mom on Sunday, and book a dentist appointment"
picture back 2 -RunaLook slate -appearance system
xcrun simctl status_bar $phone override --time "9:41"
