#!/usr/bin/env bash
# Fetches the project's binary files (fonts, images, sounds, launcher icons,
# gradle wrapper jar) from the project's public Supabase Storage bucket.
# They are kept out of git because the push channel is text-only.
set -euo pipefail
BASE="https://lyrzwgzbofuywtbedlnx.supabase.co/storage/v1/object/public/lamma/v2-assets"
fetch() {
  mkdir -p "$(dirname "$1")"
  curl -fsSL "$BASE/$1" -o "$1"
  echo "fetched $1"
}
fetch android/gradle/wrapper/gradle-wrapper.jar
fetch android/app/src/main/res/mipmap-mdpi/ic_launcher.png
fetch android/app/src/main/res/mipmap-hdpi/ic_launcher.png
fetch android/app/src/main/res/mipmap-xhdpi/ic_launcher.png
fetch android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png
fetch android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png
fetch assets/fonts/IBMPlexSansArabic-Regular.ttf
fetch assets/fonts/IBMPlexSansArabic-SemiBold.ttf
fetch assets/fonts/IBMPlexSansArabic-Bold.ttf
fetch assets/images/family.jpg
fetch assets/sfx/click.wav
fetch assets/sfx/correct.wav
fetch assets/sfx/wrong.wav
fetch assets/sfx/drumroll.wav
fetch assets/sfx/cheer.wav
fetch tool/icon_master.png
