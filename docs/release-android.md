# Android release procedure (signed APK)

Note: the default keystore env vars point at the existing `playonceaday-release.jks` keystore
(same developer key, different package id); override `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`,
`GODOT_ANDROID_KEYSTORE_RELEASE_USER` and the GitHub secrets with a new keystore if you
prefer a separate signing key for Play Tycoon.

This repo ships an `Android` export preset (`export_presets.cfg`) and a script
(`tools/build_android_release.sh`) that builds a **signed release APK**. Signing secrets are
never committed: they come from environment variables (locally) or GitHub Actions secrets (CI).

- Package id: `com.oriolpiera.playtycoon`
- Preset name: `Android` (prebuilt template, `arm64-v8a`, portrait from `project.godot`)
- Output: `build/android/playtycoon-v<version>-b<version_code>-<shortsha>.apk`

## 1. One-time local setup

### 1.1 Godot 4.8 + export templates

```bash
# Godot 4.8 editor binary (already at ~/.local/bin/godot on this machine)
godot --version   # 4.8.stable...
```

Install the matching export templates (contains `android_release.apk` and `android_debug.apk`):

```bash
VER=4.8-stable
curl -sSL -o /tmp/godot_templates.tpz \
  "https://github.com/godotengine/godot/releases/download/${VER}/Godot_v${VER}_export_templates.tpz"
TPL_DIR="$HOME/.local/share/godot/export_templates/4.8.stable"
mkdir -p "$TPL_DIR"
unzip -q /tmp/godot_templates.tpz -d /tmp/godot_tpl
mv /tmp/godot_tpl/templates/* "$TPL_DIR"/
ls "$TPL_DIR/android_release.apk"
```

### 1.2 JDK 17+ and Android SDK

Godot 4.8 needs:

- JDK 17 or newer (`java -version`); on Ubuntu: `sudo apt install openjdk-17-jdk`
- Android SDK packages: `platform-tools`, `platforms;android-36`, `build-tools;36.1.0`

With the Android command-line tools (`sdkmanager`):

```bash
export ANDROID_HOME="$HOME/Android/Sdk"       # any path you like
mkdir -p "$ANDROID_HOME/cmdline-tools"
# download https://developer.android.com/studio#command-tools (commandlinetools-linux-*.zip)
unzip -q commandlinetools-linux-*.zip -d /tmp/cmdline-tools
mv /tmp/cmdline-tools/cmdline-tools "$ANDROID_HOME/cmdline-tools/latest"
yes | "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --licenses
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" \
  "platform-tools" "platforms;android-36" "build-tools;36.1.0"
```

Point Godot to both paths (Editor Settings, or the settings file directly):

- Editor: `Editor > Editor Settings > Export > Android` → **Android SDK Path** = `$ANDROID_HOME`,
  **Java SDK Path** = your JDK folder (e.g. `/usr/lib/jvm/java-17-openjdk-amd64`).
- Or edit `~/.config/godot/editor_settings-4.8.tres`:

```ini
export/android/android_sdk_path = "/home/you/Android/Sdk"
export/android/java_sdk_path = "/usr/lib/jvm/java-17-openjdk-amd64"
```

The build script verifies these paths and tells you what is missing.

### 1.3 Release keystore (do this once, then back it up!)

```bash
mkdir -p ~/.android-keys && chmod 700 ~/.android-keys
keytool -genkey -v \
  -keystore ~/.android-keys/playonceaday-release.jks \
  -alias playonceaday -keyalg RSA -keysize 2048 -validity 10000
chmod 600 ~/.android-keys/playonceaday-release.jks
```

Notes:

- Godot requires the **keystore password and key password to be the same**.
- Keep a backup of the keystore and its password outside the repo. Losing it means you can
  no longer update an APK already installed from this signing key.
- `*.jks`, `*.keystore`, `build/` and `.godot/` are gitignored; never commit the keystore or passwords.

## 2. Build a release locally

```bash
cd ~/src/playonceaday

export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$HOME/.android-keys/playonceaday-release.jks"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="playonceaday"
# password is prompted silently, or pre-set:
# export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="..."

tools/build_android_release.sh --bump --version-name 1.0.1
```

- `--bump` increments `version/code` in `export_presets.cfg` (needed for every update).
- `--version-name X.Y.Z` sets `version/name`.
- The script runs `godot --headless --import`, exports the `Android` preset with
  `--export-release`, verifies the signature (`apksigner verify` / `keytool -printcert`)
  and prints `sha256sum`.
- Install on a connected device: `adb install -r build/android/playtycoon-v*.apk`.
- Commit the bumped `export_presets.cfg` after a release so the next version starts higher.

> Debug builds are `godot --headless --export-debug "Android" <file>` — do not ship them
> (they keep the remote debugger and debug checks enabled).

### 2.1 One-click GitHub Actions release (recommended)

Workflow: `.github/workflows/release.yml`, triggered manually from
**Actions → Release → Run workflow** with a `version` input (`X.Y.Z`). It:

1. validates the version format and that tag `vX.Y.Z` does not exist yet;
2. installs Godot 4.8, imports the project and runs the full local test gate;
3. bumps `version/name` + `version/code` in `export_presets.cfg`, commits
   `chore(release): vX.Y.Z` on a `release/vX.Y.Z` branch, opens a PR and merges it
   (required by the protected `main` ruleset);
4. creates and pushes tag `vX.Y.Z` on the merged commit;
5. calls the reusable `Android Release` workflow to build the signed APK and attach it
   to the GitHub Release.

Optional `dry_run: true` runs only validation and tests without committing, tagging or
building. The workflow needs `contents: write` + `pull-requests: write` permissions and
the repo setting **Allow GitHub Actions to create and approve pull requests** enabled.
The Android signing secrets described below are used by the called build workflow.

### 2.2 One-command local publish (may be blocked on protected main)

`tools/publish_release.sh` runs the whole release flow: clean-tree/branch/secret
checks, the local test gate, bumps `version/name` + `version/code` in `export_presets.cfg`,
commits `chore(release): vX.Y.Z`, pushes `main`, creates and pushes tag `vX.Y.Z`, watches
the Android Release workflow, and verifies the APK attached to the GitHub Release.

> `main` is protected by a ruleset that requires changes to go through a pull request,
> so the script's direct `git push origin main` is rejected. Use the **Release** workflow
> above (or open/merge the release PR first) when main is protected.

```bash
# from a clean main checkout, secrets already configured:
tools/publish_release.sh 1.0.1

# options:
tools/publish_release.sh --dry-run 1.0.1   # checks + tests only, changes nothing
tools/publish_release.sh -y 1.0.1          # no confirmation prompt
tools/publish_release.sh --no-tests 1.0.1  # skip local test gate (not recommended)
```

The version must be `X.Y.Z` (tag `vX.Y.Z`) and must not exist locally or on origin.
The committed `version/code` in `export_presets.cfg` is the single source of truth: every
release PR/tool run increments it by 1 and CI builds with that committed value, so the
Android version code increases monotonically regardless of the workflow entry point.

## 3. Release from GitHub Actions (remote)

Workflow: `.github/workflows/android-release.yml`.

### Secrets (repo Settings → Secrets and variables → Actions)

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 ~/.android-keys/playonceaday-release.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | keystore/key password |
| `ANDROID_KEY_ALIAS` | `playonceaday` |

Create the base64 value without trailing newlines:

```bash
base64 -w0 ~/.android-keys/playonceaday-release.jks | pbcopy   # or paste into the secret field
```

### Trigger a release

```bash
# tag v1.0.0 triggers the workflow; version/name = 1.0.0, version/code = committed preset value
git tag v1.0.0
git push origin v1.0.0
```

On a `v*` tag the workflow:

1. installs JDK 17, Android SDK packages (`platform-tools`, `platforms;android-36`,
   `build-tools;36.1.0`), Godot 4.8 and the export templates (cached);
2. configures Godot Editor Settings for SDK/JDK paths;
3. decodes the keystore from `ANDROID_KEYSTORE_BASE64` into `$RUNNER_TEMP`;
4. patches `version/name` (from the tag, or the `version_name` override) and runs
   `tools/build_android_release.sh` using the committed `version/code`;
5. uploads the APK as the `android-release-apk` artifact and attaches it to the GitHub Release
   for the tag.

Manual runs: Actions → **Android Release** → *Run workflow* (optional `version_name` input).
Manual runs upload the artifact but do not create a tag/release.

## 4. Troubleshooting

| Message | Fix |
|---|---|
| `missing Android export templates in .../export_templates/4.8.stable` | install templates (step 1.1) |
| `android_sdk_path is missing or invalid` / `Android SDK path must be configured` | set Editor Settings path (step 1.2) |
| `missing platforms;android-36` / `missing build-tools;36.1.0` | run the `sdkmanager` install command |
| `missing platform-tools` | install `platform-tools` |
| `keystore check failed (path/alias/password)` | check `GODOT_ANDROID_KEYSTORE_RELEASE_PATH/_USER/_PASSWORD`; keystore and key password must match |
| `Release keystore incorrectly configured` during export | same as above; prefer env vars over committed values |
| `version/code ... already used` (Play) | bump `version/code` via release PR/`--bump` |

## 5. Files

- `export_presets.cfg` — Android preset (no secrets; keystore fields blank).
- `tools/build_android_release.sh` — local/CI build + verification script.
- `.github/workflows/android-release.yml` — tag-triggered release workflow.
- `.gitignore` — ignores `build/`, `*.jks`, `*.keystore`, `.godot/`.

## 6. Obtainium updates

Releases published by the workflow above work with [Obtainium](https://obtainium.imranr.dev/) without any extra step: Obtainium tracks `https://github.com/oriolpiera/playtycoon`, picks the APK attached to the latest `v*` release, and installs it over the previous version.

Keep these invariants when releasing:

- the package stays `com.oriolpiera.playtycoon`;
- releases are signed with the same release keystore (otherwise Android rejects the in-place update);
- `version/code` increases on every release (the Release workflow and `tools/publish_release.sh` both bump the committed preset value used by CI);
- the release keeps a single `.apk` asset attached to a public GitHub Release.
