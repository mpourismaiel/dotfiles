-- Copy this file to local.lua. Keep your edited copy private.
return {
    emacs = false, -- see emacs/setup.sh. Or {workspaces={"Personal","Work"},projects={App="Work"}}
    -- look = "editorial" and the bar are picked in Appearance, not here.
    -- changeStrip = false, -- hide the small volume, brightness and keyboard notes
    -- storageFolders = {"Downloads","Desktop","Documents","Library/Caches"},
    -- activityApps = {"Emacs","iTerm2","Terminal","Code","Claude"},
    apps = {"Firefox", "Visual Studio Code", "iTerm", "Hammerspoon"},
    desktopBar = true,
    -- contexts = {{name="Personal",account="Personal"},{name="Work",account="Work"}},
    -- projectRoots = {Personal="~/Personal", Work="~/Work"},
    -- authors = {"me@example.com","me@company.example"},
    -- githubOwner = "your-github-login", -- optional, requires authenticated gh
    -- notificationApps = {Slack="Studio", Mattermost="Work", ["Microsoft Teams"]="Work", Teams="Work"},
    clipboard = false, -- true keeps what you copy, in memory
    -- clipboardSave = true, -- also keep it on disk, unencrypted, for after a restart
    -- clipboardItems = 200, -- how many, not counting pins
    -- clipboardIgnore = {"com.example.app"}, -- bundle ids whose copies are never kept
    -- clipboardKey = "cmd+shift+v", -- opens the history. Use false to turn the shortcut off
    -- meetingLead = 5, -- minutes before a meeting that its pop-up appears
    -- meetingZone = "Europe/London", -- also show each meeting in this time zone
    -- joinKey = "ctrl+alt+cmd+j", -- joins the next meeting. false turns it off
    -- recordKey = "ctrl+alt+cmd+r", -- opens the recorder, or stops a recording. false turns it off
    -- hideWhenSharing = false, -- do not go private while an app shares or records the screen
    -- taskKey = "ctrl+alt+cmd+t", -- shows the tasks due now. false turns it off
    -- taskReminders = {"10:00","13:00","16:00","19:00"}, -- false turns them off
    -- usage = true, -- record which pages you use, on this Mac only
    -- cameraWidth = 185, -- found for you. Set it only if the gap looks wrong
    -- barHeight = 33,
    repos = {
        -- os.getenv("HOME") .. "/Developer/example",
    },
    -- Optional. Map each account label to existing Sine workspace + container.
    -- firefoxRoutes = {
    --     Work = {workspace="Work", container="Work"},
    -- },
    accounts = {
        -- Remove the leading -- from each account you use. Replace the examples.
        -- {label="Personal", email="me@example.com"},
        -- {label="Work", email="me@company.example", source="Work Exchange"},
        -- {label="Work", email="me@company.example", connector={script="private/work.py"}}, -- see GUIDE.md
        -- {label="Studio", email="me@studio.example", web={
        --     mail="https://mail.google.com/",
        --     calendar="https://calendar.google.com/",
        -- }},
    },
}
