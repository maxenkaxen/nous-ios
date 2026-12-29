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
    DATA=$(xcrun simctl get_app_container "$ID" se.nous.app data)
    # Hur lång tid en av Apples egna appar tar i samma simulator, att jämföra med.
    JMF=$SECONDS
    xcrun simctl io "$ID" screenshot vyer/hem.png; HEM=$(stat -f %z vyer/hem.png)
    xcrun simctl launch "$ID" com.apple.Preferences
    while sleep 0.3; [ $((SECONDS - JMF)) -lt 90 ]; do
      xcrun simctl io "$ID" screenshot vyer/hem.png
      NU=$(stat -f %z vyer/hem.png)
      if [ "$NU" -lt $((HEM / 2)) ] && [ "$NU" -gt 120000 ]; then break; fi
    done
    echo "Apples Inställningar: $((SECONDS - JMF)) s" | tee -a vyer/start.txt
    xcrun simctl terminate "$ID" com.apple.Preferences || true
    # Tar bilden först när appen har ritat något. Den tomma startbilden är en mycket liten fil.
    # Tiden sparas, så att det syns om appen är långsam eller hänger sig vid start.
    bild() {
      local fil="vyer/$N-$2.png" borjan=$SECONDS
      xcrun simctl terminate "$ID" se.nous.app 2>/dev/null || true
      rm -f "$DATA/Documents/start.txt"
      xcrun simctl launch "$ID" se.nous.app -demo -vy "$1" -start "$(date +%s)"
      while sleep 0.3; do
        xcrun simctl io "$ID" screenshot "$fil"
        [ "$(stat -f %z "$fil")" -gt 150000 ] && break
        if [ $((SECONDS - borjan)) -gt 90 ]; then echo "$2: TOM efter 90 s" | tee -a vyer/start.txt; N=$((N+1)); return; fi
      done
      echo "$2: ritad efter $((SECONDS - borjan)) s, start $(cat "$DATA/Documents/start.txt" 2>/dev/null || echo okänd)" | tee -a vyer/start.txt
      # De här visar att texten och teckningen skrivs streck för streck.
      if [ "$2" = soker ]; then for i in $(seq -w 1 24); do xcrun simctl io "$ID" screenshot "vyer/$N-$2-skrivs-$i.png"; done; fi
      # Rörelserna ska hinna till sitt färdiga läge.
      sleep 7
      xcrun simctl io "$ID" screenshot "$fil"
      N=$((N+1))
    }
    VYER=(valkommen parkoppla ny skriver bild tanker soker chatt foljdfraga kod kodsvar bottar bot skapa botinfo djup kontakt chattar)
    for vy in "${VYER[@]}"; do bild "$vy" "$vy"; done
    # Dynamic Island syns först när appen har lämnats.
    bild on on
    xcrun simctl launch "$ID" com.apple.Preferences
    sleep 5
    xcrun simctl io "$ID" screenshot vyer/on-kompakt.png
    xcrun simctl terminate "$ID" com.apple.Preferences || true
    # Samma vy med stor text, för att se att inget trängs ihop.
    xcrun simctl ui "$ID" content_size accessibility-large
    bild foljdfraga stor-text ;;
  samla)
    rm -rf ut; mkdir ut
    echo "$2 $GITHUB_RUN_NUMBER $GITHUB_SHA" > ut/status.txt
    bash "$0" logg test
    cp vyer/*.png vyer/start.txt ut/ 2>/dev/null || true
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
