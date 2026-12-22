#!/usr/bin/env bash
# Exports the game for every platform and packs each into a zip, plus their checksums: what the
# release workflow attaches, and what the export check builds on every pull request. The names
# carry no version, so https://github.com/itriumid/felterra-cardboard-brigade/releases/latest/
# download/<name> always means the newest release; the version is in the release itself and in the
# Windows and macOS builds' own metadata, all from config/version. Needs macOS, for its codesign,
# and Godot's export templates.
#
#   GODOT=/path/to/godot tools/export.sh [output folder]
#
# GODOT defaults to `godot` on the path; the output folder to build/release.

set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
godot="${GODOT:-godot}"
out="${1:-$here/build/release}"
version=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' "$here/project.godot")
if [ -z "$version" ]; then
  echo "error: project.godot has no config/version" >&2
  exit 1
fi
name="FelterraCardboardBrigade"
title="Felterra Cardboard Brigade"
echo "Exporting version $version"

cd "$here"
rm -rf build/windows build/macos build/linux build/linux_arm
mkdir -p build/windows build/macos build/linux build/linux_arm "$out"
# As an absolute path: the zipping below happens from inside each platform's folder, where a
# relative one would point nowhere.
out="$(cd "$out" && pwd)"
rm -f "$out/${name}"_*
"$godot" --headless --path . --import > build/import.log 2>&1 || { cat build/import.log; exit 1; }
for preset in "Windows" "macOS" "Linux" "Linux ARM"; do
  echo "Exporting $preset"
  log="build/export_${preset// /_}.log"
  "$godot" --headless --path . --export-release "$preset" > "$log" 2>&1 || {
    cat "$log"
    echo "error: exporting $preset failed" >&2
    exit 1
  }
done

# Godot reports some failures in the log but still exits 0, so the files are checked too.
for file in "build/windows/$title.exe" "build/macos/$title.zip" \
  build/linux/felterra_cardboard_brigade.x86_64 build/linux_arm/felterra_cardboard_brigade.arm64; do
  if [ ! -s "$file" ]; then
    cat build/export_*.log
    echo "error: $file wasn't exported" >&2
    exit 1
  fi
done

# Every zip carries our license and the typeface's.
for folder in windows linux linux_arm; do
  cp LICENSE game/fonts/plus_jakarta_sans_license.txt "build/$folder/"
done
licenses=(LICENSE plus_jakarta_sans_license.txt)

(cd build/windows && zip -q -X "$out/${name}_windows_x86_64.zip" "$title.exe" "${licenses[@]}")
(cd build/linux && chmod +x felterra_cardboard_brigade.x86_64 && zip -q -X "$out/${name}_linux_x86_64.zip" felterra_cardboard_brigade.x86_64 "${licenses[@]}")
(cd build/linux_arm && chmod +x felterra_cardboard_brigade.arm64 && zip -q -X "$out/${name}_linux_arm64.zip" felterra_cardboard_brigade.arm64 "${licenses[@]}")

# macOS can't have a colon in a file name, so the app is renamed to match the others. The licenses
# go inside it, and it's signed again, ad hoc as Godot signed it, to cover them. The zip carries no
# macOS file metadata, so every unzip tool, not only Finder, extracts it with its seal intact.
mkdir -p build/macos/app
(cd build/macos/app && unzip -q "../$title.zip" && if [ ! -d "$title.app" ]; then mv ./*.app "$title.app"; fi)
app="build/macos/app/$title.app"
cp LICENSE game/fonts/plus_jakarta_sans_license.txt "$app/Contents/Resources/"
codesign --force --deep --sign - "$app"
codesign --verify --deep "$app"
ditto -c -k --norsrc --noextattr --noacl --keepParent "$app" "$out/${name}_macos_universal.zip"
(cd "$out" && shasum -a 256 "${name}"_*.zip > "${name}_checksums.txt")
ls -l "$out"
