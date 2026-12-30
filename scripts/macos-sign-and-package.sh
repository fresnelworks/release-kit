#!/usr/bin/env bash
set -euo pipefail

# FresnelWorks shared macOS signing, notarization, DMG/ZIP packaging,
# Sparkle 2 EdDSA appcast, JSON appcast, and Homebrew Cask pipeline.
#
# Required env vars:
#   APP_NAME          e.g. MuxBench | VeilDesk | Aria2Flow
#   BUNDLE_ID         e.g. com.fresnelworks.muxbench
#   APP_BUNDLE        Path to built .app bundle (e.g. build/MuxBench.app)
#
# Optional env vars:
#   VERSION, BUILD_NUMBER, ARCH, MIN_SYSTEM_VERSION, OUT_DIR
#   CODESIGN_IDENTITY (default: "-" ad-hoc)
#   ENTITLEMENTS_PATH (optional .entitlements for main .app)
#   NOTARY_PROFILE, NOTARY_KEYCHAIN
#   RELEASE_BASE_URL, RELEASE_NOTES_URL, APPCAST_JSON_URL, SPARKLE_FEED_URL
#   SPARKLE_PRIVATE_ED_KEY, SPARKLE_BIN_SEARCH_DIR
#   CASK_TOKEN, CASK_DESC, HOMEPAGE_URL, CASK_ZAP_EXTRA

: "${APP_NAME:?APP_NAME is required}"
: "${BUNDLE_ID:?BUNDLE_ID is required}"
: "${APP_BUNDLE:?APP_BUNDLE is required}"

if [[ ! -d "$APP_BUNDLE" ]]; then
    echo "ERROR: APP_BUNDLE does not exist: $APP_BUNDLE" >&2
    exit 1
fi

VERSION="${VERSION:-0.1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
MIN_SYSTEM_VERSION="${MIN_SYSTEM_VERSION:-14.0}"
CODESIGN_IDENTITY="${CODESIGN_IDENTITY:--}"
ENTITLEMENTS_PATH="${ENTITLEMENTS_PATH:-}"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"
NOTARY_KEYCHAIN="${NOTARY_KEYCHAIN:-}"
OUT_DIR="${OUT_DIR:-$(dirname "$APP_BUNDLE")}"

if [[ -z "${ARCH:-}" ]]; then
    ARCH="$(uname -m)"
fi

LOWER_TOKEN="$(printf '%s' "$APP_NAME" | tr '[:upper:]' '[:lower:]')"
CASK_TOKEN="${CASK_TOKEN:-$LOWER_TOKEN}"
HOMEPAGE_URL="${HOMEPAGE_URL:-https://fresnelworks.com}"
CASK_DESC="${CASK_DESC:-Native macOS application by FresnelWorks}"
RELEASE_BASE_URL="${RELEASE_BASE_URL:-https://github.com/fresnelworks/${APP_NAME}/releases/download/v${VERSION}}"
RELEASE_BASE_URL="${RELEASE_BASE_URL%/}"
RELEASE_NOTES_URL="${RELEASE_NOTES_URL:-${HOMEPAGE_URL}}"
APPCAST_JSON_URL="${APPCAST_JSON_URL:-${HOMEPAGE_URL%/}/appcast.json}"
SPARKLE_FEED_URL="${SPARKLE_FEED_URL:-${HOMEPAGE_URL%/}/appcast.xml}"
SPARKLE_PRIVATE_ED_KEY="${SPARKLE_PRIVATE_ED_KEY:-}"
SPARKLE_BIN_SEARCH_DIR="${SPARKLE_BIN_SEARCH_DIR:-$(pwd)}"

mkdir -p "$OUT_DIR"

ZIP_FILENAME="${APP_NAME}-${VERSION}-${ARCH}.zip"
DMG_FILENAME="${APP_NAME}-${VERSION}-${ARCH}.dmg"
ZIP_PATH="${OUT_DIR}/${ZIP_FILENAME}"
DMG_PATH="${OUT_DIR}/${DMG_FILENAME}"
SHA_PATH="${OUT_DIR}/SHA256SUMS.txt"
APPCAST_JSON_PATH="${OUT_DIR}/appcast.json"
SPARKLE_APPCAST_PATH="${OUT_DIR}/appcast.xml"
CASK_PATH="${OUT_DIR}/${CASK_TOKEN}.rb"

xml_escape() {
    local s="$1"
    s="${s//&/&amp;}"
    s="${s//</&lt;}"
    s="${s//>/&gt;}"
    s="${s//\"/&quot;}"
    s="${s//\'/&apos;}"
    printf '%s' "$s"
}

json_escape() {
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'\t'/\\t}"
    s="${s//$'\r'/\\r}"
    s="${s//$'\n'/\\n}"
    printf '%s' "$s"
}

if [[ -n "$NOTARY_PROFILE" && "$CODESIGN_IDENTITY" == "-" ]]; then
    echo "ERROR: NOTARY_PROFILE is set, but CODESIGN_IDENTITY is ad-hoc ('-')." >&2
    exit 1
fi

SIGN_UPDATE_BIN=""
find_sign_update() {
    SIGN_UPDATE_BIN=""
    local found=""
    found="$(find "$SPARKLE_BIN_SEARCH_DIR" -maxdepth 9 -type f -name sign_update -perm -111 -not -path "*/old_dsa_scripts/*" 2>/dev/null | head -n 1 || true)"
    if [[ -n "$found" ]]; then
        SIGN_UPDATE_BIN="$found"
    elif command -v sign_update >/dev/null 2>&1; then
        SIGN_UPDATE_BIN="$(command -v sign_update)"
    fi
}

sign_code_item() {
    local target="$1"
    local with_entitlements="${2:-0}"
    local -a cmd=(codesign --force)

    if [[ "$CODESIGN_IDENTITY" == "-" ]]; then
        cmd+=(--sign "-")
    else
        cmd+=(--options runtime --timestamp --sign "$CODESIGN_IDENTITY")
    fi

    if [[ "$with_entitlements" == "1" && -n "$ENTITLEMENTS_PATH" && -f "$ENTITLEMENTS_PATH" ]]; then
        cmd+=(--entitlements "$ENTITLEMENTS_PATH")
    fi

    cmd+=("$target")
    "${cmd[@]}"
}

sign_bundle_inside_out() {
    echo "==> [FresnelWorks] Signing ${APP_NAME}.app inside-out (identity: ${CODESIGN_IDENTITY})…"

    local sparkle_fw="$APP_BUNDLE/Contents/Frameworks/Sparkle.framework"
    if [[ -d "$sparkle_fw" ]]; then
        for ver_dir in "$sparkle_fw"/Versions/*; do
            [[ -d "$ver_dir" && ! -L "$ver_dir" ]] || continue
            for xpc in "$ver_dir"/XPCServices/*.xpc; do
                [[ -d "$xpc" && ! -L "$xpc" ]] && sign_code_item "$xpc" 0
            done
            [[ -f "$ver_dir/Autoupdate" && ! -L "$ver_dir/Autoupdate" ]] && sign_code_item "$ver_dir/Autoupdate" 0
            [[ -d "$ver_dir/Updater.app" && ! -L "$ver_dir/Updater.app" ]] && sign_code_item "$ver_dir/Updater.app" 0
        done
        sign_code_item "$sparkle_fw" 0
    fi

    for nested_dir in \
        "$APP_BUNDLE/Contents/Frameworks" \
        "$APP_BUNDLE/Contents/PlugIns" \
        "$APP_BUNDLE/Contents/XPCServices" \
        "$APP_BUNDLE/Contents/Helpers" \
        "$APP_BUNDLE/Contents/Library/LoginItems"; do
        if [[ -d "$nested_dir" ]]; then
            while IFS= read -r -d '' lib; do
                sign_code_item "$lib" 0
            done < <(find "$nested_dir" -type f \( -name "*.dylib" -o -name "*.so" \) -print0)

            while IFS= read -r -d '' bundle; do
                if [[ "$bundle" == "$sparkle_fw" || "$bundle" == "$sparkle_fw"/* ]]; then
                    continue
                fi
                sign_code_item "$bundle" 0
            done < <(find "$nested_dir" -depth -type d \( -name "*.framework" -o -name "*.xpc" -o -name "*.appex" -o -name "*.app" \) -print0)
        fi
    done

    while IFS= read -r -d '' bin; do
        if [[ "$(basename "$bin")" != "$APP_NAME" ]]; then
            sign_code_item "$bin" 0
        fi
    done < <(find "$APP_BUNDLE/Contents/MacOS" -maxdepth 1 -type f -perm -111 -print0)

    sign_code_item "$APP_BUNDLE" 1
    codesign --verify --strict --verbose=2 "$APP_BUNDLE"
}

DMG_STAGE=""
cleanup() {
    if [[ -n "$DMG_STAGE" && -d "$DMG_STAGE" ]]; then
        rm -rf "$DMG_STAGE"
    fi
}
trap cleanup EXIT

create_zip() {
    rm -f "$ZIP_PATH"
    echo "==> [FresnelWorks] Creating archive ${ZIP_FILENAME}…"
    ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"
}

create_dmg() {
    rm -f "$DMG_PATH"
    [[ -n "$DMG_STAGE" && -d "$DMG_STAGE" ]] && rm -rf "$DMG_STAGE"
    DMG_STAGE="$(mktemp -d "${OUT_DIR}/.dmg-stage.XXXXXX")"

    echo "==> [FresnelWorks] Staging drag-to-Applications DMG ${DMG_FILENAME}…"
    ditto "$APP_BUNDLE" "$DMG_STAGE/${APP_NAME}.app"
    ln -s /Applications "$DMG_STAGE/Applications"

    hdiutil create \
        -volname "${APP_NAME} ${VERSION}" \
        -srcfolder "$DMG_STAGE" \
        -ov \
        -format UDZO \
        -imagekey zlib-level=9 \
        "$DMG_PATH"

    rm -rf "$DMG_STAGE"
    DMG_STAGE=""

    if [[ "$CODESIGN_IDENTITY" != "-" ]]; then
        echo "==> [FresnelWorks] Signing ${DMG_FILENAME}…"
        codesign --force --timestamp --sign "$CODESIGN_IDENTITY" "$DMG_PATH"
    fi
}

verify_portable_dylibs() {
    local bad=""
    while IFS= read -r -d '' bin; do
        local hits
        hits="$(otool -L "$bin" 2>/dev/null | grep -E '^[[:space:]]+(/Users/|/opt/|/usr/local/|/tmp/)' | awk '{print $1}' || true)"
        if [[ -n "$hits" ]]; then
            bad+="${bin}:\n${hits}\n"
        fi
    done < <(find "$APP_BUNDLE/Contents/MacOS" -maxdepth 1 -type f -perm -111 -print0)

    if [[ -n "$bad" ]]; then
        echo "ERROR: [FresnelWorks] Non-portable local dylib dependency detected in ${APP_NAME}.app:" >&2
        printf '%b' "$bad" >&2
        exit 1
    fi
}

verify_portable_dylibs
sign_bundle_inside_out
find_sign_update

if [[ -n "$NOTARY_PROFILE" ]]; then
    if [[ -z "$SPARKLE_PRIVATE_ED_KEY" ]]; then
        echo "ERROR: NOTARY_PROFILE is set, but SPARKLE_PRIVATE_ED_KEY is missing." >&2
        exit 1
    fi
    if [[ -z "$SIGN_UPDATE_BIN" ]]; then
        echo "ERROR: NOTARY_PROFILE is set, but Sparkle 'sign_update' binary was not found." >&2
        exit 1
    fi

    notary_args=(--keychain-profile "$NOTARY_PROFILE" --wait)
    [[ -n "$NOTARY_KEYCHAIN" ]] && notary_args+=(--keychain "$NOTARY_KEYCHAIN")

    create_zip
    echo "==> [FresnelWorks] Notarizing ${ZIP_FILENAME}…"
    xcrun notarytool submit "$ZIP_PATH" "${notary_args[@]}"
    echo "==> [FresnelWorks] Stapling ticket to ${APP_NAME}.app…"
    xcrun stapler staple "$APP_BUNDLE"

    create_zip
    create_dmg
    echo "==> [FresnelWorks] Notarizing ${DMG_FILENAME}…"
    xcrun notarytool submit "$DMG_PATH" "${notary_args[@]}"
    echo "==> [FresnelWorks] Stapling ticket to ${DMG_FILENAME}…"
    xcrun stapler staple "$DMG_PATH"

    xcrun stapler validate "$APP_BUNDLE"
    xcrun stapler validate "$DMG_PATH"
    codesign --verify --strict --verbose=2 "$APP_BUNDLE"
    spctl -a -vvv -t exec "$APP_BUNDLE"
    spctl -a -vvv -t open --context context:primary-signature "$DMG_PATH"
else
    create_zip
    create_dmg
    echo "==> [FresnelWorks] Skipping notarization (NOTARY_PROFILE not set)."
fi

(
    cd "$OUT_DIR"
    shasum -a 256 "$DMG_FILENAME" "$ZIP_FILENAME" > "$SHA_PATH"
)

DMG_SHA256="$(shasum -a 256 "$DMG_PATH" | awk '{print $1}')"
DMG_SIZE_BYTES="$(stat -f%z "$DMG_PATH")"
ZIP_SIZE_BYTES="$(stat -f%z "$ZIP_PATH")"
PUBLISHED_AT="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
PUB_DATE_RFC2822="$(LC_ALL=C date -u +"%a, %d %b %Y %H:%M:%S +0000")"
DOWNLOAD_URL="${RELEASE_BASE_URL}/${DMG_FILENAME}"
ZIP_DOWNLOAD_URL="${RELEASE_BASE_URL}/${ZIP_FILENAME}"

cat > "$APPCAST_JSON_PATH" <<EOF
{
  "version": "$(json_escape "$VERSION")",
  "build": "$(json_escape "$BUILD_NUMBER")",
  "publishedAt": "$(json_escape "$PUBLISHED_AT")",
  "minSystemVersion": "$(json_escape "$MIN_SYSTEM_VERSION")",
  "downloadURL": "$(json_escape "$DOWNLOAD_URL")",
  "sha256": "$(json_escape "$DMG_SHA256")",
  "sizeBytes": ${DMG_SIZE_BYTES},
  "releaseNotesURL": "$(json_escape "$RELEASE_NOTES_URL")"
}
EOF
python3 -m json.tool "$APPCAST_JSON_PATH" >/dev/null

SPARKLE_ED_SIG_ATTR=""
if [[ -n "$SPARKLE_PRIVATE_ED_KEY" && -n "$SIGN_UPDATE_BIN" ]]; then
    SPARKLE_ED_SIG="$(printf '%s' "$SPARKLE_PRIVATE_ED_KEY" | "$SIGN_UPDATE_BIN" -p --ed-key-file - "$ZIP_PATH" | tr -d '[:space:]')"
    if [[ -n "$SPARKLE_ED_SIG" ]]; then
        SPARKLE_ED_SIG_ATTR=" sparkle:edSignature=\"$(xml_escape "$SPARKLE_ED_SIG")\""
    elif [[ -n "$NOTARY_PROFILE" ]]; then
        echo "ERROR: Sparkle sign_update returned empty signature." >&2
        exit 1
    fi
fi

cat > "$SPARKLE_APPCAST_PATH" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:dc="http://purl.org/dc/elements/1.1/">
  <channel>
    <title>${APP_NAME} Updates</title>
    <link>$(xml_escape "$SPARKLE_FEED_URL")</link>
    <description>Official signed macOS releases for ${APP_NAME} by FresnelWorks.</description>
    <language>en</language>
    <item>
      <title>${APP_NAME} $(xml_escape "$VERSION")</title>
      <pubDate>$(xml_escape "$PUB_DATE_RFC2822")</pubDate>
      <sparkle:version>$(xml_escape "$BUILD_NUMBER")</sparkle:version>
      <sparkle:shortVersionString>$(xml_escape "$VERSION")</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$(xml_escape "$MIN_SYSTEM_VERSION")</sparkle:minimumSystemVersion>
      <sparkle:releaseNotesLink>$(xml_escape "$RELEASE_NOTES_URL")</sparkle:releaseNotesLink>
      <enclosure url="$(xml_escape "$ZIP_DOWNLOAD_URL")" length="${ZIP_SIZE_BYTES}" type="application/octet-stream"${SPARKLE_ED_SIG_ATTR}/>
    </item>
  </channel>
</rss>
EOF
xmllint --noout "$SPARKLE_APPCAST_PATH" 2>/dev/null || true

ARCH_CLAUSE=""
if [[ "$ARCH" == "arm64" ]]; then
    ARCH_CLAUSE=$'  depends_on arch: :arm64\n'
elif [[ "$ARCH" == "x86_64" ]]; then
    ARCH_CLAUSE=$'  depends_on arch: :intel\n'
fi

CASK_URL_TEMPLATE="${RELEASE_BASE_URL/v${VERSION}/v#{version}}/${APP_NAME}-#{version}-${ARCH}.dmg"
cat > "$CASK_PATH" <<EOF
cask "${CASK_TOKEN}" do
  version "${VERSION}"
  sha256 "${DMG_SHA256}"

  url "${CASK_URL_TEMPLATE}"
  name "${APP_NAME}"
  desc "${CASK_DESC}"
  homepage "${HOMEPAGE_URL}"

  livecheck do
    url "${APPCAST_JSON_URL}"
    strategy :json do |json|
      json["version"]
    end
  end

${ARCH_CLAUSE}  depends_on macos: ">= :sonoma"

  app "${APP_NAME}.app"

  zap trash: [
    "~/Library/Application Support/${APP_NAME}",
    "~/Library/Caches/${BUNDLE_ID}",
    "~/Library/Preferences/${BUNDLE_ID}.plist",
    "~/Library/Saved Application State/${BUNDLE_ID}.savedState",
  ]
end
EOF

echo "==> [FresnelWorks] Release artifacts ready in ${OUT_DIR}:"
echo "    DMG:      $DMG_PATH"
echo "    ZIP:      $ZIP_PATH"
echo "    SHA256:   $SHA_PATH"
echo "    Appcast:  $APPCAST_JSON_PATH"
echo "    Sparkle:  $SPARKLE_APPCAST_PATH"
echo "    Cask:     $CASK_PATH"
