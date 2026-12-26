-- luacheck settings (https://github.com/lunarmodules/luacheck): luacheck YNMLootTracker
-- Catches globals written by mistake (a stray one can taint Blizzard's UI) and unused or shadowed names.
std = "lua51"
max_line_length = 160
unused_args = false
ignore = {
    "113",          -- reading a global the config doesn't list: the WoW API
    "211/ADDON",    -- every file starts with `local ADDON, ns = ...`
}
files["YNMLootTracker/Strings.lua"] = { max_line_length = false }
-- The only globals the addon may write.
globals = {
    "YNMLootTrackerDB", "SLASH_YNMLOOTTRACKER1", "SlashCmdList", "YNMLootTracker_OnAddonCompartmentClick",
}
