#!/bin/zsh
# Taps through Runa in the simulator:  zsh walk.sh <simulator id> <test>...
# Runa has to be installed there already. Pictures go to /tmp/runa-shots, everything else to
# /tmp/runa-check, so nothing is left in the project.
phone=$1; shift
mkdir -p /tmp/runa-shots /tmp/runa-check
walks=()
for walk in "$@"; do walks+=(-only-testing:TapTests/WalkTests/$walk); done
caffeinate -i xcodebuild test -project ${0:A:h}/Tap.xcodeproj -scheme Tap -destination "platform=iOS Simulator,id=$phone" \
  -derivedDataPath /tmp/runa-check/ddtap -parallel-testing-enabled NO $walks > /tmp/runa-check/walk.log 2>&1
grep -E "^WALK|: error:|^Test Case.*(passed|failed)|^\*\* TEST" /tmp/runa-check/walk.log | cut -c1-420
