# Maestro Mobile Test Automation

[![Maestro Android CI](https://github.com/birantdogan/maestro-mobile-automation/actions/workflows/maestro-android.yml/badge.svg)](https://github.com/birantdogan/maestro-mobile-automation/actions/workflows/maestro-android.yml)

**[View the latest published Maestro report](https://birantdogan.github.io/maestro-mobile-automation/)** · [All CI runs](https://github.com/birantdogan/maestro-mobile-automation/actions/workflows/maestro-android.yml)

This portfolio project uses **Maestro** to test the native Android Settings app (`com.android.settings`). The [test suite](#test-coverage) covers navigation, search, connectivity, and settings that should persist after the app restarts.

With the [local environment](#running-tests-locally) ready and the emulator running, execute the full suite from the repository root in WSL2.

```bash
./scripts/run-maestro.sh
```

The runner prints the path to the [HTML report](#local-results) for each run.

## Tech Stack

| Technology | Purpose |
|---|---|
| Maestro and YAML | Define and execute mobile UI tests |
| Android Emulator | Run the Settings app on a virtual device |
| Android Debug Bridge (ADB) | Connect to the emulator and check its state |
| Java 17 | Run the Maestro CLI |
| Windows 11 and WSL2 Ubuntu | Host the emulator on Windows and run tests from Linux |
| Bash and PowerShell | Run local tests and manage the Android environment |
| GitHub Actions | Run the suite and publish test artifacts in CI |
| Git and GitHub | Track changes on feature branches and review them in pull requests |

## Test Coverage

Each flow can run individually or as part of the suite. Select a flow to view its YAML file.

<!-- maestro-coverage:start -->

**15 YAML flows**

| Flow file | Scenario |
|---|---|
| [settings-airplane-mode-persistence.yaml](.maestro/settings-airplane-mode-persistence.yaml) | Airplane mode stays enabled after Settings reopens. The flow then turns it off. |
| [settings-airplane-mode-toggle.yaml](.maestro/settings-airplane-mode-toggle.yaml) | The switch reflects both the enabled and disabled states. |
| [settings-battery-validation.yaml](.maestro/settings-battery-validation.yaml) | The usage summary, Battery Saver, and battery percentage options are visible. |
| [settings-dark-theme-persistence.yaml](.maestro/settings-dark-theme-persistence.yaml) | Dark theme stays enabled after Settings reopens. The flow then turns it off. |
| [settings-dark-theme.yaml](.maestro/settings-dark-theme.yaml) | The theme switch changes state when toggled. |
| [settings-display-navigation.yaml](.maestro/settings-display-navigation.yaml) | Brightness, screen timeout, display size, and navigation options are visible. |
| [settings-network-navigation.yaml](.maestro/settings-network-navigation.yaml) | The Internet screen is reachable and lists `AndroidWifi`. |
| [settings-search-negative.yaml](.maestro/settings-search-negative.yaml) | An unknown query is entered correctly and returns no results. |
| [settings-search-positive.yaml](.maestro/settings-search-positive.yaml) | Searching for `Battery` opens the correct result and shows **Battery Saver**. |
| [settings-security-validation.yaml](.maestro/settings-security-validation.yaml) | App security, device unlock, account security, and device protection options are visible. |
| [settings-smoke.yaml](.maestro/settings-smoke.yaml) | Settings opens and displays **Network & internet**. |
| [settings-sound-validation.yaml](.maestro/settings-sound-validation.yaml) | Volume controls, the ringtone setting, and vibration options are visible. |
| [settings-storage-validation.yaml](.maestro/settings-storage-validation.yaml) | Storage lists app, media, document, and other categories. |
| [settings-wifi-toggle-recovery.yaml](.maestro/settings-wifi-toggle-recovery.yaml) | Wi-Fi reconnects to `AndroidWifi` after being turned off and back on. |
| [settings-wifi-validation.yaml](.maestro/settings-wifi-validation.yaml) | The emulator shows `AndroidWifi` as connected. |

<!-- maestro-coverage:end -->

### Testing Approach

- **Search.** The positive flow matches both `android:id/title` and the text `Battery` so the search field cannot satisfy the result check. It retries the query once if needed.
- **Persistence.** The tests close and reopen Settings before checking the switch again. The emulator stays running throughout the test.
- **Layout differences.** The sound flow accepts either `Phone ringtone` or `Ringtone`. It returns to **Alarm volume** before looking for **Vibration & haptics**, so the two options can appear in either order.

## Project Structure

```text
maestro-mobile-automation/
├── .githooks/
│   └── pre-commit                # Update coverage from staged flows
├── .github/
│   └── workflows/
│       ├── maestro-android.yml
│       └── readme.yml
├── .maestro/                     # YAML flows listed in Test Coverage
├── reports/
│   ├── report.html               # Sample report
│   └── local/                    # Generated locally and ignored by Git
├── scripts/
│   ├── connect-adb.sh
│   ├── run-maestro.sh
│   ├── start-adb-background.sh
│   ├── start-android.ps1
│   └── update-readme.py
├── .gitignore
└── README.md
```

## Prerequisites

The local setup uses Windows 11 with Ubuntu on WSL2.

- **Windows** — Android Studio, Android SDK Platform-Tools, and a Pixel 6 emulator with English system labels. The local suite was tested on Android API 36.
- **WSL2** — Bash, Java 17, Maestro CLI, and the Linux ADB client. The runner uses `$HOME/android-tools/platform-tools/adb` when available and otherwise looks for `adb` on `PATH`.

Use a dedicated emulator. Some flows clear Settings app data, change the system theme, or temporarily disconnect Wi-Fi. The Wi-Fi tests expect an active connection to `AndroidWifi`.

## Running Tests Locally

### 1. Start the Android Emulator

Start the emulator from **Device Manager** in Android Studio. The Bash runner connects to an existing emulator and waits up to 60 seconds for Android to finish booting.

### 2. Verify ADB Connectivity

From Windows PowerShell, check that the Windows ADB server can see the emulator.

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" devices -l
```

Look for an emulator such as `emulator-5554` with the state `device`.

### 3. Configure WSL2 Connectivity

From Ubuntu, check whether the Linux ADB client can reach the Windows ADB server.

```bash
ADB_SERVER_SOCKET=tcp:127.0.0.1:5037 timeout 10s adb devices -l
```

If both terminals list the same emulator, continue to step 4. If the Windows server is unreachable from WSL, check your networking configuration. The documented setup uses mirrored networking in `%UserProfile%\.wslconfig` on Windows.

```ini
[wsl2]
networkingMode=mirrored
```

If you change this file, save your work in all WSL sessions. Run the following command in PowerShell, reopen Ubuntu, and repeat the connectivity check.

```powershell
wsl --shutdown
```

### 4. Run Smoke or Regression

For a quick check of Settings startup and navigation, run the flows tagged `smoke`.

```bash
./scripts/run-maestro.sh smoke
```

For the full suite, run the following command or omit the argument. Both commands run the entire `.maestro/` directory, including smoke and untagged flows. Android CI also runs the full suite.

```bash
./scripts/run-maestro.sh regression
```

To include a new flow in smoke, add `smoke` to its `tags` list before the `---` separator. For example, a flow header can look like this.

```yaml
appId: com.android.settings
tags:
  - smoke
---
```

Use a suite name on its own. If the shell reports `Permission denied`, run `chmod +x scripts/run-maestro.sh` once.

### 5. Run Selected Tests

To check only the Settings launch screen, pass the individual flow path.

```bash
./scripts/run-maestro.sh .maestro/settings-smoke.yaml
```

Pass multiple paths to run a subset, such as both search flows.

```bash
./scripts/run-maestro.sh .maestro/settings-search-positive.yaml .maestro/settings-search-negative.yaml
```

### Runner Configuration

| Environment variable | Default | Purpose |
|---|---|---|
| `ANDROID_SERIAL` | `emulator-5554` | Select a running Android emulator by serial number. |
| `ADB_SERVER_SOCKET` | `tcp:127.0.0.1:5037` | Connect to the Windows ADB server. |
| `MAESTRO_DRIVER_STARTUP_TIMEOUT` | `60000` | Set the Maestro driver startup timeout in milliseconds. |
| `MAESTRO_REPORT_FORMAT` | `HTML-DETAILED` | Choose `HTML-DETAILED` or `HTML`. |

To target a second emulator, use the serial reported by `adb devices -l`.

```bash
ANDROID_SERIAL=emulator-5556 ./scripts/run-maestro.sh .maestro/settings-smoke.yaml
```

The runner creates a temporary directory under `$HOME` to keep driver APKs out of WSL's `/tmp`. It temporarily disables stylus handwriting to prevent the handwriting tutorial from interrupting text entry. On exit, it removes the temporary directory and attempts to restore the previous handwriting setting.

## Updating Test Coverage

Keep standalone tests directly under `.maestro/`. The [generator](scripts/update-readme.py) lists `.yaml` and `.yml` files in alphabetical order, excluding hidden files, `config.yaml`, `config.yml`, and subdirectories. Keep helper flows in a subdirectory.

For a custom description, put a comment such as `# Covers: Bluetooth turns on and off.` above the flow header. Otherwise the generator uses the filename. Only the marked section under [Test Coverage](#test-coverage) is generated. Past test results stay unchanged.

### Automatic updates in WSL

The [pre-commit hook](.githooks/pre-commit) requires Python 3.8+ and Git. If this clone already uses hooks, integrate the command below into your existing pre-commit hook instead of replacing it.

```bash
python3 scripts/update-readme.py --staged
```

For a clone without other hooks, enable the repository hooks once from the project root.

```bash
git config --local core.hooksPath .githooks
```

Stage your flow changes and commit as usual. The hook includes the updated table and count in the same commit. If the README needs an update and has unstaged edits, the hook stops so you can review them.

### Manual updates and CI

To regenerate from files on disk and verify the result, run the following commands and review the diff before staging the README.

```bash
python3 scripts/update-readme.py
python3 scripts/update-readme.py --check
git diff -- README.md
```

The [README check](.github/workflows/readme.yml) runs on pushes and pull requests targeting `main`. It fails if the count, links, or descriptions are stale. It has read-only access to the repository.

## Continuous Integration (CI/CD)

[GitHub Actions](https://github.com/birantdogan/maestro-mobile-automation/actions) runs the suite on pushes and pull requests targeting `main`. The [workflow](.github/workflows/maestro-android.yml) runs Maestro directly on an Ubuntu runner.

### CI Environment

| Configuration | Value |
|---|---|
| Runner | Ubuntu |
| Java | 17 |
| Android API | 37.0 |
| System image | Google APIs Play Store (`google_apis_playstore`) |
| Architecture | `x86_64` |
| Emulator profile | Pixel 6 |

### CI Workflow

1. Check out the repository and set up Java, the Android SDK, and Maestro.
2. Start the emulator and disable animations.
3. Disable stylus handwriting and verify the setting.
4. Run the full suite and generate a detailed HTML report.
5. Upload available reports and debug artifacts, including after a test failure.
6. After a successful test run on a push to `main`, publish the HTML report to GitHub Pages.

### CI Test Execution

```bash
maestro test --format HTML-DETAILED --output report.html .maestro/
```

## Test Results & Reporting

### Local Results

On 26 December 2026, the local API 36 emulator completed **15 of 15 flows in 4m 46s**. The smoke flow also passed on its own in 9 seconds.

Each local test run writes to a separate directory. The runner prints the output path in the terminal.

```text
reports/local/<timestamp>-<run-id>/
├── console.log
└── report.html
```

Open `report.html` in a browser to review the results. If Maestro stops before it generates a report, check `console.log`. Git ignores `reports/local/`, and local runs leave the [sample HTML report](reports/report.html) unchanged.

### CI Results

The [public report](https://birantdogan.github.io/maestro-mobile-automation/) shows the most recent successful deployment from `main`. Pull requests and failed test runs leave the published report unchanged. Only `report.html` is copied to the site as `index.html`. Debug logs and screenshots stay in the Actions artifacts.

For initial setup, select **Settings → Pages → Build and deployment → Source → GitHub Actions** in the repository. The report link becomes active after the first successful deployment.

Open the relevant [GitHub Actions run](https://github.com/birantdogan/maestro-mobile-automation/actions) and download the available artifacts from its summary.

| Artifact | Contents |
|---|---|
| `maestro-html-report` | The HTML report for that CI run. Extract the archive and open `report.html` in a browser. |
| `maestro-debug-artifacts` | Logs and command details, plus screenshots and UI hierarchies when Maestro captures a failure. |

### Failure Analysis

Start with the failed command in the flow's `logs/maestro.log`. Compare the screenshot with the matching JSON file in `screen-hierarchy/` to see which screen and labels were visible. Check `logs/device-logcat.txt` for Android errors at the same timestamp.

If a flow passes locally but fails in CI, compare the API level, the text on screen, and the state left by the preceding flow. For example, a search query can appear in the input field even when the results list is empty.

## Key Features

- Run the full suite or selected flows with one Bash command.
- Check ADB connectivity and Android boot readiness before starting Maestro.
- Exercise search, settings persistence, and Wi-Fi recovery on the native Settings app.
- Keep local reports separate and preserve the test exit status when logging output.

## Future Improvements

- Run the same suite on multiple Android API levels in CI.
- Add negative cases for interrupted connections and unavailable settings.
- Track first-attempt failures separately from successful retries.
- Extend the test approach to another mobile app and evaluate iOS coverage.

## About

This project demonstrates **mobile test automation, test design, and CI integration** through practical Android Settings scenarios. It also covers the environment issues that can affect repeatability, including ADB connectivity, emulator readiness, and differences between Android versions.
