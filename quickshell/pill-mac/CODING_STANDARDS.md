# Coding standards

For review. What a script can check belongs in `tests/static.sh` instead.

## Code that asks a server

- **Survives a reload.** The last good answer is saved, shown at once after a reload with the time it was read, and kept when a refresh fails. Save only what the page needs: no message text, no secrets.
- **Backs off.** A failure doubles the wait, up to an hour. Success resets it.
- **Asks rarely.** Anything behind a sign-in asks at most every 15 minutes. A page being opened is not a reason to ask again.
- **Stops at a refused sign-in.** Only the person starts the next try. Repeats can lock an account.
- **Has a test for each of these**, with a fake server. `tests/accounts.lua` is the pattern.

## Drawings

- **A new drawing keeps the old one's behaviour.** When a drawing is replaced, each thing the theme's line in `looks` in `hammerspoon/themes.js` says it does still happens in the new one: alerts, private mode, blink or swing, and the still state.
- **The reviewer names the code that does each**, by file and function. What has no code is a finding: draw it, or change the line.

New drawings once lost Venom's red eyes and blink and the Spider-Verse swing while the theme text still promised them.

## Text from other people

- **It is never HTML.** Names of networks, devices, files, windows, meetings, mail and alerts go through `esc` before they join a string, or in with `textContent`. `btn` escapes its value and title itself; its label is HTML.
- **A picture goes through `pic`**, which lets only picture data in, so a page never fetches an address.
- **`tests/untrusted.js` knows the field.** Add a new field there with `x("…")`. It draws every page with quotes and brackets in each name.
