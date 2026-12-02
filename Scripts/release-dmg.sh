#!/bin/zsh
# Builds Cafe.dmg the way AnyAction ships: Developer ID signature, hardened
# runtime, a styled window (background, Cafe on the left, Applications on the
# right), notarized and stapled so it opens with a double-click on any Mac.
#
#   Scripts/release-dmg.sh               the real release
#   Scripts/release-dmg.sh --dry-run     ad-hoc signed, no notarization (to try the layout)
#   Scripts/release-dmg.sh --skip-layout plain window
#
# Needs, once, on this Mac (the same ones AnyAction's scripts/release.sh uses):
#   - the "Developer ID Application" certificate of team 3KK6H4J24W in the keychain
#   - a notarytool keychain profile, by default "MainLabNotary":
#       xcrun notarytool store-credentials MainLabNotary --apple-id … --team-id 3KK6H4J24W
set -euo pipefail

team="3KK6H4J24W"
notary_profile="${CAFE_NOTARY_PROFILE:-MainLabNotary}"
dry_run=false
layout=true
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=true ;;
    --skip-layout) layout=false ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

root="${0:A:h:h}"
build="$root/.build/release"
archive="$build/Cafe.xcarchive"
export_dir="$build/export"
staging="$build/dmg"
rw_dmg="$build/Cafe-rw.dmg"
dmg="$root/Cafe.dmg"
background="$root/Scripts/dmg_bg.tiff"

say() { print -P "%F{cyan}▸ $1%f"; }
fail() { print -P "%F{red}✘ $1%f" >&2; exit 1; }

rm -rf "$build" "$dmg"
mkdir -p "$build"

if $dry_run; then
  say "Building (ad-hoc signed, dry run)"
  xcodebuild -project "$root/Cafe.xcodeproj" -scheme Cafe -configuration Release \
    -derivedDataPath "$build/dd" CODE_SIGN_IDENTITY=- ENABLE_HARDENED_RUNTIME=YES build -quiet
  mkdir -p "$export_dir"
  cp -R "$build/dd/Build/Products/Release/Cafe.app" "$export_dir/"
else
  security find-identity -v -p codesigning | grep -q "Developer ID Application: .*($team)" \
    || fail "no Developer ID Application certificate for team $team"
  xcrun notarytool history --keychain-profile "$notary_profile" >/dev/null 2>&1 \
    || fail "no notarytool keychain profile \"$notary_profile\""
  say "Archiving with Developer ID"
  xcodebuild -project "$root/Cafe.xcodeproj" -scheme Cafe -configuration Release \
    -archivePath "$archive" archive -quiet \
    DEVELOPMENT_TEAM="$team" CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="Developer ID Application" \
    ENABLE_HARDENED_RUNTIME=YES OTHER_CODE_SIGN_FLAGS=--timestamp
  cat > "$build/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>developer-id</string>
  <key>teamID</key><string>$team</string>
  <key>signingStyle</key><string>manual</string>
</dict></plist>
PLIST
  xcodebuild -exportArchive -archivePath "$archive" -exportPath "$export_dir" \
    -exportOptionsPlist "$build/ExportOptions.plist" -quiet
fi

app="$export_dir/Cafe.app"
[[ -d "$app" ]] || fail "the build produced no Cafe.app"
say "Checking the signature"
codesign --verify --deep --strict "$app"
if ! $dry_run; then
  # Read whole first: grep -q stopping early would break codesign's pipe under pipefail.
  details=$(codesign -dvv "$app" 2>&1)
  [[ $details == *"flags="*"(runtime)"* ]] || fail "hardened runtime is off"
fi

say "Laying out the disk image"
# Laid out without the Finder, by AnyAction's DiskImage.swift (MainLab's shared DMG layout):
# nothing opens on screen, the image is filled while mounted hidden in a private folder.
disk_image_tool="${MAINLAB_DISKIMAGE:-$root/../xcode/AnyAction/scripts/release/DiskImage.swift}"
mkdir -p "$staging"
cp -R "$app" "$staging/"
ln -s /Applications "$staging/Applications"
hdiutil create -quiet -volname "Cafe" -srcfolder "$staging" -fs HFS+ -format UDRW -size 60m -ov "$rw_dmg"

if $layout && [[ -f "$background" && -f "$disk_image_tool" ]]; then
  xcrun swiftc -O -o "$build/DiskImage" "$disk_image_tool"
  mount_point="$build/volume"
  mkdir -p "$mount_point"
  hdiutil attach -quiet -nobrowse -noautoopen -noverify -readwrite -mountpoint "$mount_point" "$rw_dmg"
  cp "$background" "$mount_point/.background.tiff"
  if [[ -f "$app/Contents/Resources/AppIcon.icns" ]]; then
    cp "$app/Contents/Resources/AppIcon.icns" "$mount_point/.VolumeIcon.icns"
    # The flag that says the volume has an icon of its own.
    xattr -wx com.apple.FinderInfo "0000000000000000040000000000000000000000000000000000000000000000" "$mount_point"
  fi
  # The background is 720x480; its two cards hold the icons at these centers.
  DMG_VOLUME=Cafe DMG_APP=Cafe.app DMG_WIDTH=720 DMG_HEIGHT=480 \
    DMG_APP_X=190 DMG_APPLICATIONS_X=530 DMG_ICONS_Y=222 \
    "$build/DiskImage" layout "$mount_point"
  rm -rf "$mount_point/.fseventsd" "$mount_point/.Trashes" "$mount_point/.Spotlight-V100"
  sync
  for try in 1 2 3 4 5; do hdiutil detach -quiet "$mount_point" && break; sleep $try; done
elif $layout; then
  print -P "%F{yellow}! no background or no DiskImage.swift ($disk_image_tool): plain window%f"
fi

say "Compressing"
hdiutil convert -quiet "$rw_dmg" -format ULFO -o "$dmg"
rm -f "$rw_dmg"

if $dry_run; then
  print -P "%F{yellow}! dry run: not signed with Developer ID, not notarized%f"
else
  say "Signing and notarizing the disk image"
  codesign --sign "Developer ID Application" --timestamp "$dmg"
  xcrun notarytool submit "$dmg" --keychain-profile "$notary_profile" --wait
  xcrun stapler staple "$dmg"
  spctl -a -t open --context context:primary-signature -v "$dmg"
fi

print -P "%F{green}✔ $dmg%f"
print "Publish it for sale with Web/deploy.sh (mainlab.es/cafe). The copy that comes with AnyAction is anyaction.app/downloads/Cafe.dmg."
