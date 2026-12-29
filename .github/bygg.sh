#!/bin/bash
# Stegen i bygget. Resultaten läggs på egna grenar: app, appfel, bygglogg och bilder.
set -euo pipefail
# Filer som påverkar hur appen ser ut. Ändras någon av dem tas nya bilder.
SYNLIGT='^(App/(Views|Art|Fonts|Assets\.xcassets)/|App/(Look|NousApp)\.swift|App/Model/(Demo|Blocks|Quill|Bot|Greeting)\.swift|Shared/|Island/|UITests/|project\.yml)'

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
    # Simulatorn startar medan testerna kompileras. Tiderna sparas, så att det syns vad som är långsamt.
    mkdir -p vyer
    # shellcheck disable=SC2086
    xcodebuild build-for-testing -project Nous.xcodeproj -scheme Nous -destination "id=$ID" -derivedDataPath build CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER" $SNABBT | tee test.log | tail -20
    echo "testerna kompilerade: $SECONDS s" | tee -a vyer/start.txt
    xcrun simctl bootstatus "$ID" >/dev/null || true
    echo "simulatorn igång: $SECONDS s" | tee -a vyer/start.txt
    # shellcheck disable=SC2086
    xcodebuild test-without-building -project Nous.xcodeproj -scheme Nous -destination "id=$ID" -parallel-testing-enabled NO -derivedDataPath build CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER" $SNABBT | tee -a test.log | tail -60 || { echo "testerna föll: $SECONDS s" | tee -a vyer/start.txt; exit 1; }
    echo "testerna klara: $SECONDS s" | tee -a vyer/start.txt ;;
  valj)
    # Bilderna tas bara när något som syns har ändrats sedan de senaste bilderna, som ligger på grenen bilder.
    # Går det inte att jämföra tas de. [bilder] eller [utan bilder] i meddelandet till ändringen bestämmer i stället.
    SVAR=ja
    TEXT=$(git log -1 --format=%B)
    case "$TEXT" in
      *'[bilder]'*) echo 'bilder: begärda' ;;
      *'[utan bilder]'*) SVAR=nej; echo 'bilder: bortvalda' ;;
      *)
        GREN=bilder; [ "${GITHUB_REF_NAME:-main}" = main ] || GREN="bilder-$GITHUB_REF_NAME"
        FORRA=$(gh api "repos/$GITHUB_REPOSITORY/commits/$GREN" --jq '.commit.message' 2>/dev/null | head -1 | grep -oE '[0-9a-f]{40}' || true)
        if [ -n "$FORRA" ] && FILER=$(gh api "repos/$GITHUB_REPOSITORY/compare/$FORRA...$GITHUB_SHA" --jq '.files[].filename'); then
          SYNS=$(echo "$FILER" | grep -E "$SYNLIGT" || true)
          if [ -z "$SYNS" ]; then SVAR=nej; echo "bilder: inget synligt ändrat sedan $FORRA"; else echo "bilder: ändrat sedan $FORRA:"; echo "$SYNS"; fi
        else
          echo 'bilder: inget att jämföra med'
        fi ;;
    esac
    [ "${BILDER:-false}" = true ] && SVAR=ja
    echo "svar=$SVAR" | tee -a "$GITHUB_OUTPUT" ;;
  bilder)
    # En bild av varje vy, med påhittat innehåll. Appen bläddrar själv, för varje start tar upp till en minut.
    mkdir -p vyer
    xcrun simctl install "$ID" build/Build/Products/Debug-iphonesimulator/Nous.app
    xcrun simctl status_bar "$ID" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 || true
    DATA=$(xcrun simctl get_app_container "$ID" se.nous.app data)/Documents
    foto() { xcrun simctl io "$ID" screenshot "vyer/$1.png" 2>/dev/null || true; }
    oppna() {
      xcrun simctl terminate "$ID" se.nous.app 2>/dev/null || true
      rm -f "$DATA/start.txt" "$DATA/vy.txt" "$DATA/on.txt"
      xcrun simctl launch "$ID" se.nous.app -demo "$@" -start "$(date +%s)"
    }
    # Väntar tills appen har skrivit filen, som finns först när den har ritat något.
    vanta() { local n=0; until [ -s "$DATA/$1" ]; do sleep 0.2; n=$((n+1)); [ $n -lt 600 ] || { echo "$1 kom aldrig" | tee -a vyer/start.txt; return 1; }; done; }
    oppna -vy valkommen -rundtur
    N=1
    while vanta vy.txt; do
      VY=$(cat "$DATA/vy.txt"); [ "$VY" = slut ] && break
      # De här visar att texten och teckningen skrivs streck för streck.
      case "$VY" in soker|bottar) for i in 1 2 3 4 5; do foto "$N-$VY-skrivs-$i"; done; sleep 3 ;; esac
      foto "$N-$VY"
      rm -f "$DATA/vy.txt"
      N=$((N+1))
    done
    echo "starten: $(cat "$DATA/start.txt" 2>/dev/null || echo okänd), alla bilder $SECONDS s" | tee -a vyer/start.txt
    # Dynamic Island syns först när appen har lämnats.
    oppna -vy on; vanta on.txt || true; foto on-framme
    echo "$(cat "$DATA/on.txt" 2>/dev/null || true)" | tee -a vyer/start.txt
    xcrun simctl launch "$ID" com.apple.Preferences; sleep 5; foto on-kompakt
    # Går den inte att rita säger iOS varför här, från simulatorn.
    xcrun simctl spawn "$ID" log show --last 2m --style compact --predicate '(eventMessage CONTAINS "se.nous" OR process == "NousIsland") AND (eventMessage CONTAINS[c] "fail" OR eventMessage CONTAINS[c] "error" OR eventMessage CONTAINS[c] "exceed" OR eventMessage CONTAINS[c] "limit" OR eventMessage CONTAINS[c] "too " OR eventMessage CONTAINS[c] "crash" OR eventMessage CONTAINS "New state" OR eventMessage CONTAINS "fileSize" OR eventMessage CONTAINS "exited")' 2>/dev/null | cut -c1-900 | head -150 > vyer/on-logg.txt || true
    for F in ~/Library/Logs/DiagnosticReports/NousIsland*.ips; do [ -f "$F" ] && { echo "== krasch"; grep -E '"(type|signal|indicator|symbol|sourceFile)"' "$F" | head -40; } >> vyer/on-logg.txt; done || true
    xcrun simctl terminate "$ID" com.apple.Preferences || true
    # Samma vy med stor text, för att se att inget trängs ihop.
    xcrun simctl ui "$ID" content_size accessibility-large
    oppna -vy foljdfraga; vanta start.txt || true; sleep 6; foto stor-text
    touch vyer/klart ;;
  svep)
    # shellcheck disable=SC2086
    TEST_RUNNER_MAPP="$PWD/vyer" xcodebuild test -project Nous.xcodeproj -scheme Svep -destination "id=$ID" -parallel-testing-enabled NO -derivedDataPath build CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER" $SNABBT > svep.log 2>&1 || { tail -60 svep.log; exit 1; }
    tail -5 svep.log ;;
  samla)
    rm -rf ut; mkdir ut
    echo "$2 $GITHUB_RUN_NUMBER $GITHUB_SHA" > ut/status.txt
    bash "$0" logg test
    bash "$0" logg svep
    cp vyer/*.png vyer/*.txt ut/ 2>/dev/null || true
    [ -f vyer/klart ] || echo 'inga nya bilder, de senaste ligger på grenen bilder' >> ut/status.txt
    bash "$0" lagg bygglogg
    if [ -f vyer/klart ]; then rm -rf ut; mkdir ut; cp vyer/*.png ut/; bash "$0" lagg bilder; fi ;;
  logg)
    if [ -f "$2.log" ]; then
      { grep -E "error:|warning:|failed|passed|\*\* " "$2.log" | sort -u | head -120; tail -60 "$2.log"; } > "ut/$2.txt" || true
    fi ;;
  lagg)
    # Bygg av grenen prov får inte skriva över de riktiga resultaten.
    GREN=$2; [ "${GITHUB_REF_NAME:-main}" = main ] || GREN="$2-$GITHUB_REF_NAME"
    cd ut
    git init -q -b "$GREN"
    git add -Af
    git -c user.name=bygge -c user.email=bygge@localhost commit -qm "v$GITHUB_RUN_NUMBER $GITHUB_SHA"
    git push -qf "https://x-access-token:$GH_TOKEN@github.com/$GITHUB_REPOSITORY.git" "$GREN" ;;
  *) echo "okänt steg: $1"; exit 2 ;;
esac
