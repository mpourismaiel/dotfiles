# Installing Pill for someone

Pill is a Hammerspoon panel around the MacBook camera. It needs macOS and does not run in Quickshell. Follow these steps in order. Ask the person before anything marked **ask**.

## Rules

- Never overwrite an existing `~/.hammerspoon/init.lua`. The installer refuses to; keep it that way.
- Personal settings go only in `hammerspoon/local.lua` (ignored by Git). Never commit it, or anything in `hammerspoon/private/`.
- Never ask for or store passwords, tokens or recovery codes.
- macOS permissions need the person’s own click. Tell them which switch and wait.

## Install

1. Check for Hammerspoon: `ls /Applications/Hammerspoon.app`. If it is missing, **ask**, then `brew install --cask hammerspoon`.
2. From `quickshell/pill-mac` in the checkout:

   ```sh
   cp -n hammerspoon/local.example.lua hammerspoon/local.lua
   ./install.sh
   open -a Hammerspoon
   ```

   `install.sh` links `~/.hammerspoon/init.lua` to this checkout, so the checkout must stay where it is. Exit code 0 means linked. Exit code 1 means another init.lua exists: **ask**, then add this line to that file instead, with the real path.

   ```lua
   dofile(os.getenv("HOME") .. "/dotfiles/quickshell/pill-mac/hammerspoon/init.lua")
   ```

3. If Hammerspoon was already running, choose **Reload Config** from its menu.

## Permissions

Ask the person to allow Hammerspoon in System Settings → Privacy & Security.

| Permission | Needed for |
| --- | --- |
| Accessibility | Windows, desktops, clicks outside, the deck and alerts. Reload after granting |
| Screen Recording | Region capture |
| Location Services | The Wi-Fi name only |
| Calendars, Automation → Mail | Only when `accounts` is set |

## Settings

Edit `hammerspoon/local.lua`. Every option is commented in `local.example.lua`. The usual ones:

- `apps`: up to four names from /Applications.
- `cameraWidth`: leave it out. Set it only if the gap beside the camera looks wrong.
- `clipboard`: **ask** before turning it on. It keeps copied text, images and files in memory. `clipboardSave` also keeps them on disk, unencrypted: ask about that separately.
- `accounts`: labels and email addresses that already work in Apple Mail and Calendar.

Theme, palette and bar are chosen in the Pill, under Tools → Appearance.

## Verify

The checks use the `hs` command. If it is missing, run `hs.ipc.cliInstall()` in the Hammerspoon console.

```sh
hs -c 'print(pill.view:isVisible(), hs.accessibilityState())' </dev/null
```

Expect `true true`. Then have the person press ⌃⌥⌘P, open Tray, and press ⌃⌥⌘Space for the launcher. If clipboard history is on, ⌘⇧V opens it.

With Node and Python 3 installed, `./tests/check.sh` runs the full check and must end with `PASS`. `./tests/integration.sh` tests a hidden copy with temporary data and prints a count followed by no errors. Keep the mouse still while `check.sh` runs. It opens each page.

If the capsules are missing, read the Hammerspoon console. An error usually names the line in local.lua to fix.

## Update and remove

- Update: `git pull --ff-only`, compare `local.example.lua` with `local.lua`, then reload.
- Remove: check `readlink ~/.hammerspoon/init.lua` points here, delete only that link and reload. Preferences stay in Hammerspoon until **ask**, then clear the `pill.` keys.
