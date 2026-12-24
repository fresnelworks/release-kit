# FresnelWorks Release Kit

Shared macOS code signing (inside-out with Sparkle XPC/Autoupdate/Updater support), Apple Notarization + stapling, UDZO DMG + ZIP packaging, SHA256SUMS, Sparkle 2 EdDSA `appcast.xml`, JSON `appcast.json`, and Homebrew Cask generation for **MuxBench**, **VeilDesk**, and **Aria2Flow**.

## Components

- `scripts/macos-sign-and-package.sh` — Single source of truth for macOS release signing, notarization, packaging, and metadata generation.
- `.github/workflows/macos-release.yml` — GitHub Reusable Workflow (`workflow_call`) shared across all three repositories.
- `homebrew-tap/` — Ready-to-push `fresnelworks/homebrew-tap` repository template.

## Required Organization Secrets (GitHub)

Configure once at `github.com/organizations/fresnelworks/settings/secrets/actions`:

- `APPLE_DEVELOPER_CERT_P12_BASE64`
- `APPLE_DEVELOPER_CERT_PASSWORD`
- `APPLE_CODESIGN_IDENTITY`
- `APPLE_NOTARY_APPLE_ID`
- `APPLE_NOTARY_TEAM_ID`
- `APPLE_NOTARY_APP_PASSWORD`
- Per-repo secret: `SPARKLE_PRIVATE_ED_KEY`
