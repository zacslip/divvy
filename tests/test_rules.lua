-- The project's rules (CONTRIBUTING.md), checked on the source itself, and the CurseForge build.
local function read(path)
    local f = assert(io.open(path, "rb"), "missing " .. path)
    local s = f:read("*a")
    f:close()
    return s
end

local FORBIDDEN = {
    { "UISpecialFrames", "taints Blizzard's panel code" },
    { "ShowUIPanel", "panel functions taint Blizzard's UI" },
    { "HideUIPanel", "panel functions taint Blizzard's UI" },
    { "COMBAT_LOG", "the combat log is Blizzard-only on Forever" },
    { "CombatLogGet", "the combat log is Blizzard-only on Forever" },
    { "StaticPopup", "game pop-ups break under Forever's gamepad UI" },
    { "hooksecurefunc", "we don't hook Blizzard functions" },
    { "RunScript", "no running strings as code" },
    { "loadstring", "no running strings as code" },
    { "SetCVar", "don't change the player's game settings" },
    { "SendChatMessage", "this addon never chats for the player" },
    { "SendAddonMessage", "only Share.lua sends, and only to officers" },
    { "ChatFrame", "opening the game's chat box taints what's typed next" },
    { "ChatEdit_", "opening the game's chat box taints what's typed next" },
    { 'UnitName("player")', "only the first word of a name on Forever: use Names.Of" },
}
local ESCAPES = { a = true, b = true, f = true, n = true, r = true, t = true, v = true,
    ["\\"] = true, ['"'] = true, ["'"] = true, ["\n"] = true }

local files = LIST_LUA("YNMLootTracker")
check(#files >= 9, #files .. " source files checked")
local toc, strings = read("YNMLootTracker/YNMLootTracker.toc"), read("YNMLootTracker/Strings.lua")
local bad = {}
for _, f in ipairs(files) do
    local s = read(f)
    local code = s:gsub("%-%-[^\n]*", "")
    for _, rule in ipairs(FORBIDDEN) do
        if code:find(rule[1], 1, true) and not (rule[1] == "SendAddonMessage" and f:find("Share.lua", 1, true)) then bad[#bad + 1] = f .. " uses " .. rule[1] .. ": " .. rule[2] end
    end
    if not f:find("Strings.lua", 1, true) then
        for line in s:gmatch("[^\n]+") do
            if #line > 160 then bad[#bad + 1] = f .. " has a line over 160 letters (luacheck): " .. line:sub(1, 50) end
        end
    end
    if s:find("\r", 1, true) then bad[#bad + 1] = f .. " has Windows line endings (keep LF)" end
    -- "Interface\Icons" with single backslashes loses them, and the texture silently doesn't load.
    local i = 1
    while true do
        local a = code:find("\\", i, true)
        if not a then break end
        local c = code:sub(a + 1, a + 1)
        if not ESCAPES[c] and not c:match("%d") then bad[#bad + 1] = f .. " has a broken backslash before " .. c end
        i = a + 2
    end
    local name = f:gsub("^YNMLootTracker/", ""):gsub("/", "\\")
    if not toc:find("\n" .. name .. "\n", 1, true) then bad[#bad + 1] = name .. " isn't in the .toc" end
    if not f:find("Strings.lua", 1, true) then
        for k in code:gmatch("L%.([%u][%w_]+)") do
            if not strings:find("\nL." .. k .. " =", 1, true) then bad[#bad + 1] = "missing string L." .. k .. " in " .. f end
        end
    end
end
local share = read("YNMLootTracker/Share.lua")
check(share:find('local CHANNEL, MAX = "OFFICER"', 1, true) and not share:find("GUILD\"", 1, true) and not share:find("WHISPER", 1, true),
    "messages only go to the officer channel")
for _, b in ipairs(bad) do check(false, b) end
check(#bad == 0, "every file keeps the rules")
check(toc:find("## Interface: 16001", 1, true) ~= nil, "the .toc targets Forever")
local version = toc:match("## Version: (%d+%.%d+%.%d+)")
check(version ~= nil and read("CHANGELOG.md"):find("\n## " .. version, 1, true) ~= nil, "the version has a changelog entry")

-- The CurseForge build: no test raids, and the window still works.
check(read(".pkgmeta"):find("YNMLootTracker/Dev.lua", 1, true) ~= nil, ".pkgmeta leaves Dev.lua out")
PACKAGED = true
local ns = LoadAddon("YNMLootTracker", "YNMLootTracker")
FireEvent("PLAYER_ENTERING_WORLD")
SlashCmdList.YNMLOOTTRACKER("")
Tick(2)
check(ns.Dev == nil and not find(function(o) return o._text == "Test raid: 20" end), "players get no test raid buttons")
check(YNMLootTrackerFrame:IsShown() and #ERRORS == 0, "the players' build opens without errors (" .. (ERRORS[1] or "none") .. ")")
