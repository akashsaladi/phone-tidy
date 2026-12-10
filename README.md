<div align="center">

# Phone Tidy

**Keeps an Android phone's internal storage free by moving files to the memory card and clearing junk, every time the phone is plugged into a Windows PC.**

[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white)](https://learn.microsoft.com/powershell/)
[![Android](https://img.shields.io/badge/Android-11%2B-3DDC84?logo=android&logoColor=white)](https://developer.android.com/)
[![adb](https://img.shields.io/badge/adb-platform--tools-3DDC84?logo=android&logoColor=white)](https://developer.android.com/tools/releases/platform-tools)
[![License](https://img.shields.io/badge/License-not%20chosen-lightgrey)](#license)

[Overview](#overview) •
[Results](#key-results) •
[How it works](#how-it-works) •
[Quick start](#quick-start) •
[Project structure](#project-structure) •
[Team](#team)

</div>

---

## Table of contents

- [Overview](#overview)
- [Key results](#key-results)
- [How it works](#how-it-works)
- [Quick start](#quick-start)
- [Usage](#usage)
- [Project structure](#project-structure)
- [Output files](#output-files)
- [Troubleshooting](#troubleshooting)
- [Team](#team)
- [Acknowledgements](#acknowledgements)
- [License](#license)

---

## Overview

On Android 11 and later, apps like WhatsApp and Quick Share can only save to internal storage, even when the phone has a big memory card. Internal storage slowly fills up while the card sits half empty. Moving files by hand works, but nobody remembers to do it.

Phone Tidy does it for you over USB. It needs no root and no app on the phone.

- **`phone-tidy.sh`** runs on the phone. It moves files to the card, deletes old WhatsApp backups and leftover APK installers, and clears app caches.
- **`phone-tidy.ps1`** runs on the PC. It checks that the phone is plugged in, sends the phone script over adb, and writes a log.
- **`install-task.ps1`** creates a Windows scheduled task that starts the PC script every 30 minutes. It only does real work once a day, and only while the phone is connected.

> **Bottom line:** plug the phone in about once a week and internal storage stays tidy. It only moves files to the card and removes files that can be safely regenerated; it never touches app data, logins or anything already on the card.

---

## Key results

Measured on a realme 11x 5G (Android 15, 128 GB internal + 256 GB card).

| Run | Moved to card | Deleted | Internal free before | Internal free after |
|---|---:|---|---:|---:|
| First cleanup (same rules, run by hand) | ~1.9 GB (Quick Share, Pictures, a few download folders) | 5 old WhatsApp backups, 5 APKs, thumbnail cache | 36 GB | **40 GB** |
| Test runs on the same day | nothing new | app caches, 1 old APK | 40 GB | 40 GB (35 to 213 MB freed per run) |

Most of the gain comes the first time. After that each run stops things piling up again.

---

## How it works

```mermaid
flowchart LR
    A["Windows Task Scheduler<br/>every 30 min"] --> B["phone-tidy.ps1"]
    B -->|"phone not plugged in<br/>or already ran today"| X["exit"]
    B -->|"adb push + shell"| C["phone-tidy.sh<br/>on the phone"]
    C --> D["move Quick Share + Pictures<br/>to memory card"]
    C --> E["delete old WhatsApp backups,<br/>old APKs, thumbnails"]
    C --> F["clear app caches"]
    C -->|"output"| G["tidy.log"]
```

1. **Schedule:** the task starts `phone-tidy.ps1` every 30 minutes, hidden.
2. **Checks:** the PC script stops straight away if adb is missing, if no phone (or more than one) is connected, or if it already ran in the last 20 hours.
3. **Push and run:** it copies `phone-tidy.sh` to `/data/local/tmp` on the phone, runs it with `adb shell`, then deletes the copy.
4. **Move:** on the phone, files in `Download/Quick Share` and `Pictures` that are older than one hour move to the same folders on the memory card. Subfolders are kept. A file is skipped if the card already has one with the same name.
5. **Clean:** it deletes dated WhatsApp and WhatsApp Business backups (`msgstore-YYYY-MM-DD…`) as long as the current `msgstore.db.crypt15` exists, APK files in `Download` older than 7 days, and the gallery thumbnail cache. Then it runs `pm trim-caches` to clear app caches.
6. **Report:** free space before and after, plus every file it deleted, goes into `tidy.log`.

If the memory card isn't inserted, the phone script stops before touching anything.

---

## Quick start

### Prerequisites

- Windows 10 or 11 with PowerShell 5.1 (built in)
- [Android SDK Platform-Tools](https://developer.android.com/tools/releases/platform-tools) (`adb`)
- An Android phone with a memory card set up as portable storage
- USB debugging turned on: *Settings → About phone → tap Build number 7 times*, then *Developer options → USB debugging*

### 1. Clone the repository

```powershell
git clone https://github.com/akashsaladi/phone-tidy.git
cd phone-tidy
```

### 2. Configure (optional)

The scripts find the phone and the memory card by themselves. You only need a config file if adb isn't in the default SDK folder, or if you plug in more than one Android device.

```powershell
Copy-Item config.example.ps1 config.ps1
notepad config.ps1
```

### 3. Test it once

Plug the phone in, accept the "Allow USB debugging?" prompt on the phone, then run:

```powershell
powershell -ExecutionPolicy Bypass -File .\phone-tidy.ps1 -Force
Get-Content .\tidy.log -Tail 20
```

It takes about 10 to 30 seconds, depending on how many files it moves.

### 4. Schedule it

```powershell
powershell -ExecutionPolicy Bypass -File .\install-task.ps1
```

From now on it runs by itself whenever the phone is plugged in, at most once a day.

### macOS / Linux

There's no scheduler setup for these yet, but you can run the phone script directly:

```bash
adb push phone-tidy.sh /data/local/tmp/
adb shell sh /data/local/tmp/phone-tidy.sh
```

---

## Usage

If Windows blocks the scripts, put `powershell -ExecutionPolicy Bypass -File` in front of each command, as in the quick start.

| Command | What it does | Time |
|---|---|---|
| `.\phone-tidy.ps1` | Runs only if the phone is connected and it hasn't run in 20 hours | < 1 s if skipped |
| `.\phone-tidy.ps1 -Force` | Runs now, ignoring the once-a-day limit | 10 to 30 s |
| `.\install-task.ps1` | Creates or replaces the "Phone Tidy" scheduled task | instant |
| `.\uninstall-task.ps1` | Removes the scheduled task (scripts and log stay) | instant |
| `adb shell sh /data/local/tmp/phone-tidy.sh 1A2B-3C4D` | Runs the phone script for a specific card ID | 10 to 30 s |

**Changing what gets moved:** the folders are set near the middle of `phone-tidy.sh`:

```sh
move_tree "$INT/Download/Quick Share" "$CARD/Download/Quick Share"
move_tree "$INT/Pictures" "$CARD/Pictures"
```

Add another `move_tree` line for any other folder you want on the card.

---

## Project structure

```
phone-tidy/
├── README.md              ← you are here
├── phone-tidy.ps1         ← PC side: checks, pushes and runs the phone script, logs output
├── phone-tidy.sh          ← phone side: moves files, deletes junk, clears caches
├── install-task.ps1       ← creates the "Phone Tidy" scheduled task
├── uninstall-task.ps1     ← removes the scheduled task
├── config.example.ps1     ← optional settings (copy to config.ps1)
├── .gitattributes         ← keeps phone-tidy.sh on Unix line endings
└── .gitignore             ← keeps config.ps1 and run files out of git
```

---

## Output files

These are created next to the scripts and are not committed.

| File | What it contains |
|---|---|
| `tidy.log` | One block per run: files moved, files deleted, free space before and after. Trimmed to the last 2000 lines once it passes 512 KB |
| `last-run.txt` | Time of the last successful run, used for the once-a-day limit |
| `config.ps1` | Your local settings, if you made one |

---

## Troubleshooting

| Problem | Fix |
|---|---|
| Nothing appears in `tidy.log` | Run `adb devices`. The phone must show as `device`, not `unauthorized`. Unlock it and accept the USB debugging prompt |
| Log says `NO_CARD` | The memory card isn't mounted, or it's set up as internal (adopted) storage. Set `$CardId` in `config.ps1` if the card ID isn't detected |
| Two phones plugged in, nothing happens | By design it won't guess. Set `$Serial` in `config.ps1` |
| `SKIP (already on card)` lines | A file with the same name is already on the card. Phone Tidy never overwrites; compare the two and delete one yourself |
| `phone-tidy.sh: not found` or `\r` errors | The script got Windows line endings, usually from a ZIP download. Clone with git instead, so `.gitattributes` keeps Unix endings |
| Want it to stop | `.\uninstall-task.ps1` |

---

## Team

| Name | Role | GitHub |
|---|---|---|
| **Harsha Siva Akash Saladi** | Author | [@akashsaladi](https://github.com/akashsaladi) |

---

## Acknowledgements

- [Android SDK Platform-Tools](https://developer.android.com/tools/releases/platform-tools) for `adb`
- [Toybox](https://landley.net/toybox/), the command-line tools built into Android that the phone script uses

---

## License

No license chosen yet. All rights reserved; ask before reusing the code.
