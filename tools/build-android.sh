#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
build_home="${GODOT_BUILD_HOME:-$repo_root/dist/.android-build}"
sdk_root="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$build_home/android-sdk}}"
output_dir="$repo_root/dist"
build_tools_version=36.1.0
godot_version=4.7.2-stable
godot_prefix="Godot_v$godot_version"
godot_url="https://github.com/godotengine/godot-builds/releases/download/$godot_version"
godot_bin="${GODOT_BIN:-$build_home/bin/${godot_prefix}_linux.x86_64}"
java_home="${JAVA_HOME:-}"
if [[ -z "$java_home" ]]; then
	java_command="$(command -v java)"
	java_home="$(dirname "$(dirname "$(readlink -f "$java_command")")")"
fi
if [[ ! -x "$java_home/bin/keytool" ]]; then
	echo "Java 17+ with keytool is required. Set JAVA_HOME to its installation directory." >&2
	exit 1
fi

export XDG_CONFIG_HOME="$build_home/config"
export XDG_DATA_HOME="$build_home/data"
export XDG_CACHE_HOME="$build_home/cache"
downloads="$build_home/downloads"
template_dir="$XDG_DATA_HOME/godot/export_templates/4.7.2.stable"
mkdir -p "$downloads" "$template_dir" "$XDG_CONFIG_HOME/godot" "$XDG_CACHE_HOME" "$output_dir"

download_verified() {
	local url="$1" destination="$2" checksum="$3"
	if [[ ! -f "$destination" ]]; then
		curl --fail --location --retry 3 "$url" --output "$destination.part"
		printf '%s  %s\n' "$checksum" "$destination.part" | sha256sum --check --status
		mv -- "$destination.part" "$destination"
	else
		printf '%s  %s\n' "$checksum" "$destination" | sha256sum --check
	fi
}

if [[ ! -x "$godot_bin" && -z "${GODOT_BIN:-}" ]]; then
	download_verified "$godot_url/${godot_prefix}_linux.x86_64.zip" "$downloads/godot.zip" \
		cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4
	unzip -oq "$downloads/godot.zip" -d "$(dirname "$godot_bin")"
fi
if [[ ! -x "$godot_bin" || "$("$godot_bin" --version)" != 4.7.2.stable.official.* ]]; then
	echo "Godot 4.7.2 stable is required. Set GODOT_BIN to a matching executable." >&2
	exit 1
fi

if [[ ! -s "$template_dir/android_debug.apk" || ! -s "$template_dir/android_release.apk" ]]; then
	download_verified "$godot_url/${godot_prefix}_export_templates.tpz" "$downloads/export_templates.tpz" \
		f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011
	unzip -oqj "$downloads/export_templates.tpz" templates/android_debug.apk templates/android_release.apk -d "$template_dir"
fi

build_tools="$sdk_root/build-tools/$build_tools_version"
if [[ ! -x "$sdk_root/platform-tools/adb" || ! -s "$sdk_root/platforms/android-36/android.jar" || ! -x "$build_tools/apksigner" || ! -x "$build_tools/zipalign" ]]; then
	sdkmanager="$sdk_root/cmdline-tools/latest/bin/sdkmanager"
	if [[ ! -x "$sdkmanager" ]]; then
		download_verified "https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip" \
			"$downloads/android-command-line-tools.zip" 2d2d50857e4eb553af5a6dc3ad507a17adf43d115264b1afc116f95c92e5e258
		mkdir -p "$sdk_root/cmdline-tools"
		unzip -oq "$downloads/android-command-line-tools.zip" -d "$sdk_root/cmdline-tools"
		mv "$sdk_root/cmdline-tools/cmdline-tools" "$sdk_root/cmdline-tools/latest"
	fi
	printf 'y\n%.0s' {1..100} > "$build_home/accept-sdk-licenses"
	"$sdkmanager" --sdk_root="$sdk_root" --licenses < "$build_home/accept-sdk-licenses"
	"$sdkmanager" --sdk_root="$sdk_root" "platform-tools" "platforms;android-36" "build-tools;$build_tools_version"
fi

debug_key="$build_home/debug.keystore"
if [[ ! -f "$debug_key" ]]; then
	"$java_home/bin/keytool" -genkeypair -keystore "$debug_key" -storepass android \
		-alias androiddebugkey -keypass android -dname "CN=Android Debug,O=Android,C=US" \
		-keyalg RSA -keysize 2048 -validity 10000
fi

python3 - "$XDG_CONFIG_HOME/godot/editor_settings-4.7.tres" "$java_home" "$sdk_root" "$debug_key" <<'PY'
import json
import sys
from pathlib import Path

settings = {
    "export/android/java_sdk_path": sys.argv[2],
    "export/android/android_sdk_path": sys.argv[3],
    "export/android/debug_keystore": sys.argv[4],
    "export/android/debug_keystore_user": "androiddebugkey",
    "export/android/debug_keystore_pass": "android",
}
contents = '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
contents += "".join(f"{key} = {json.dumps(value, ensure_ascii=False)}\n" for key, value in settings.items())
Path(sys.argv[1]).write_text(contents, encoding="utf-8")
PY

"$godot_bin" --headless --path "$repo_root/game" --editor --import 2>&1 | tee "$build_home/import.log"
"$godot_bin" --headless --path "$repo_root/game" --quit-after 10 2>&1 | tee "$build_home/startup.log"
if grep -E 'SCRIPT ERROR:|Parse Error:|^ERROR:' "$build_home/startup.log" ||
	grep -E 'SCRIPT ERROR:|Parse Error:' "$build_home/import.log"; then
	echo "Godot reported an error while loading the game." >&2
	exit 1
fi

apk="$output_dir/polar-signal.apk"
rm -f -- "$apk" "$apk.sha256"
"$godot_bin" --headless --path "$repo_root/game" --export-debug Android "$apk"
test -s "$apk"
"$build_tools/apksigner" verify --verbose --print-certs "$apk"
"$build_tools/zipalign" -c -P 16 4 "$apk"
(cd "$output_dir" && sha256sum polar-signal.apk > polar-signal.apk.sha256)
ls -lh "$apk"
