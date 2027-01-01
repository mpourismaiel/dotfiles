// What differs between the computers the Pill runs on. The host puts HOST in front
// of the scripts: ui.lua on a Mac, webui.py on Linux. platform picks the words.
// off lists what this computer cannot do, so no page shows a dead button for it.
// camera is false on a screen without one, so the small drawings leave it out.
// tools and tiles replace the Mac's own lists when they are given.
const can=name=>!(HOST.off||[]).includes(name);
const words={
  mac:{search:"Search the Mac with Spotlight",clipboardOff:"Set clipboard = true in local.lua to keep what you copy.",
    clipKeys:"↩ Copy　⌥↩ Paste　⌥P Pin　⌥⌫ Delete",key:"⌘",accountHelp:"Check access in System Settings",
    wifiHidden:"macOS hides the names. Allow Hammerspoon in Location Services.",
    bluetoothBlocked:"macOS blocks Bluetooth for Hammerspoon. Add it with + in Privacy & Security → Bluetooth, once.",
    bluetoothTool:"To connect from here: brew install blueutil",recordOff:"Set usage = true in local.lua first. Suggestions come from that record, which stays on this Mac.",noRepos:"Add repositories in local.lua to see Git activity."},
  linux:{search:"Search files, settings and more",clipboardOff:"Clipboard history needs cliphist.",
    clipKeys:"↩ Copy　Alt+⌫ Delete",key:"Alt+",accountHelp:"Check the account in Settings",
    wifiHidden:"The names are hidden.",bluetoothBlocked:"Bluetooth is blocked.",bluetoothTool:"Bluetooth is not available.",recordOff:"Turn on “Find habits in how I use this computer” in Settings, under Habit Tracker. Suggestions come from that record, which stays on this computer.",
    noRepos:"Add project folders and your commit e-mail in Settings, under Productivity."}
}[HOST.platform]||{};
// Pages that this person turned off, or that this computer does not have.
const shown=name=>!list(data.hide).includes(name.toLowerCase());
