# SimpleSign

An on-device iOS IPA signer. Add a certificate, upload an IPA, change its name, bundle ID, version or icon, sign it, and install it.

## Build with GitHub Actions

1. Push this repo to GitHub (branch `main`).
2. The **IPA** workflow runs automatically, or start it from the Actions tab.
3. Download `SimpleSign.ipa` from the Releases page (tag `latest`) or from the run's artifacts.

The IPA is unsigned. Sign it once with any certificate you have, install it, and from then on use SimpleSign itself.

## Layout

```
Sources/
  Entry/     app entry point
  Domain/    certificate, package, build and signing-plan models
  Storage/   on-disk records and the observable workspace
  Engine/    IPA reading, Info.plist editing, re-signing (Zsign)
  OTA/       local HTTPS install server
  Screens/   SwiftUI screens
  Shared/    small reusable views and helpers
Assets/      app icon
Bundled/     install-server certificate (fetched during the build)
project.yml  XcodeGen project description
```

## Signing

Signing is done by [Zsign](https://github.com/khcrysalis/Zsign-Package), fetched at build time. Check its license before distributing the app or choosing a license for this repo.

## Install

The app runs a small HTTPS server on the device and hands iOS an `itms-services://` link. `local.backloop.dev` resolves to `127.0.0.1` and has a public certificate. The certificate is bundled at build time and refreshed when you install, if you're online.

## Settings

Change `PRODUCT_BUNDLE_IDENTIFIER` and `CFBundleDisplayName` in `project.yml`.
