#!/bin/bash
# Stegen i bygget. Resultaten läggs på egna grenar: app, appfel och bygglogg.
set -euo pipefail

case "$1" in
  forbered)
    # shellcheck disable=SC2012
    X=$(ls -d /Applications/Xcode_26*.app 2>/dev/null | sort -V | tail -1 || true)
    if [ -z "$X" ]; then echo "Den här Macen saknar Xcode 26:"; ls -d /Applications/Xcode*; exit 1; fi
    sudo xcode-select -s "$X"
    xcodebuild -version
    # Färdigt program i stället för brew, som tar flera minuter. Kontrollsumman låser versionen.
    curl -fsSL --retry 3 -o /tmp/xcodegen.zip https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip
    echo "85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b  /tmp/xcodegen.zip" | shasum -a 256 -c -
    unzip -q /tmp/xcodegen.zip -d /tmp
    /tmp/xcodegen/bin/xcodegen generate ;;
  app)
    rm -rf Payload ut; mkdir -p Payload ut
    # shellcheck disable=SC2086
    if xcodebuild build -project Nous.xcodeproj -scheme Nous -configuration Release -destination 'generic/platform=iOS' -derivedDataPath build CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER" $SNABBT | tee bygg.log | tail -40; then
      cp -R build/Build/Products/Release-iphoneos/Nous.app Payload/
      zip -qry ut/Nous.ipa Payload
      bash "$0" lagg app
    else
      bash "$0" logg bygg
      bash "$0" lagg appfel
      exit 1
    fi ;;
  test)
    ID=$(xcrun simctl list devices available -j | jq -er '[.devices | to_entries[] | select(.key | contains(".iOS-26-")) | .value[] | select(.name | startswith("iPhone"))] | ((map(select(.name == "iPhone 17 Pro")) | last) // last) | .udid')
    echo "ID=$ID" >> "$GITHUB_ENV"
    xcrun simctl boot "$ID" &
    # shellcheck disable=SC2086
    xcodebuild test -project Nous.xcodeproj -scheme Nous -destination "id=$ID" -parallel-testing-enabled NO -derivedDataPath build CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER" $SNABBT | tee test.log | tail -60 ;;
  bilder)
    # En bild av varje vy, med påhittat innehåll.
    mkdir -p vyer
    xcrun simctl install "$ID" build/Build/Products/Debug-iphonesimulator/Nous.app
    xcrun simctl status_bar "$ID" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 || true
    N=1
    VYER=(valkommen parkoppla ny skriver tanker soker chatt foljdfraga kod kodsvar kontakt chattar)
    for vy in "${VYER[@]}"; do
      xcrun simctl terminate "$ID" se.nous.app 2>/dev/null || true
      xcrun simctl launch "$ID" se.nous.app -demo -vy "$vy"
      # Simulatorn är långsam, och bilden ska visa det färdiga läget.
      sleep 13
      xcrun simctl io "$ID" screenshot "vyer/$N-$vy.png"
      N=$((N+1))
    done
    # Samma startskärm med stor text, för att se att inget trängs ihop.
    xcrun simctl ui "$ID" content_size accessibility-large
    xcrun simctl terminate "$ID" se.nous.app 2>/dev/null || true
    xcrun simctl launch "$ID" se.nous.app -demo -vy foljdfraga
    sleep 13
    xcrun simctl io "$ID" screenshot "vyer/$N-stor-text.png" ;;
  samla)
    rm -rf ut; mkdir ut
    echo "$2 $GITHUB_RUN_NUMBER $GITHUB_SHA" > ut/status.txt
    bash "$0" logg test
    cp vyer/*.png ut/ 2>/dev/null || true
    bash "$0" lagg bygglogg ;;
  logg)
    if [ -f "$2.log" ]; then
      { grep -E "error:|warning:|failed|passed|\*\* " "$2.log" | sort -u | head -120; tail -60 "$2.log"; } > "ut/$2.txt" || true
    fi ;;
  lagg)
    cd ut
    git init -q -b "$2"
    git add -Af
    git -c user.name=bygge -c user.email=bygge@localhost commit -qm "v$GITHUB_RUN_NUMBER $GITHUB_SHA"
    git push -qf "https://x-access-token:$GH_TOKEN@github.com/$GITHUB_REPOSITORY.git" "$2" ;;
  *) echo "okänt steg: $1"; exit 2 ;;
esac
