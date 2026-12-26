-- Every piece of text the player reads.
local ADDON, ns = ...

local L = {}
ns.L = L

L.ADDON = "YNM Loot Tracker"
L.TITLE = "Raid Loot Tracker"

-- Tabs
L.TAB_ROSTER = "Roster"
L.TAB_LOOT = "Loot Tracker"
L.TAB_DROPS = "New Loot"
L.TAB_DROPS_N = "New Loot (%d)"
L.TAB_SETTINGS = "Settings"

-- Loot waiting to be counted
L.DROPS_TITLE = "New loot"
L.DROPS_HINT = "+1 counts it for that player. Click the name if it went to someone else."
L.DROPS_EMPTY = "Nothing waiting. Epics your raid receives show here until you count or skip them."
L.DROPS_MORE = "%d more in the New Loot tab"
L.SKIP = "X"
L.SKIP_TIP = "Don't count this one"
L.SKIP_TIP_2 = "It leaves the list. Nobody's count changes."
L.PICK = "Who got %s?"
L.PICK_TIP = "Click if it went to someone else."
L.CLOSE = "Close"
L.CLOSE_TIP = "Shows again with the next loot. To stop it for good: Settings tab."
L.ITEM_LOADING = "Item %d"

-- Settings
L.SET_WINDOW = "Show the loot window"
L.SET_WINDOW_HINT = "A small window with the item and the player when someone in your raid receives an epic. Off: use the New Loot tab."
L.SET_RARES = "Include rare (blue) items"
L.SET_RARES_HINT = "Blue items wait to be counted too, not just epics."
L.SET_MINIMAP = "Show the minimap button"
L.SET_MINIMAP_HINT = "Without it, /ynmloot opens the window."
L.SET_CENTER = "Move the windows back"

-- Roster
L.GROUP = "Group %d"
L.PLUS = "+1"
L.MINUS = "-1"
L.PLUS_TIP = "One piece of loot for %s"
L.PLUS_TIP_2 = "Clicked by mistake? Take it off on the Loot Tracker tab."
L.PLUS_OFF = "+1 works once you're inside the raid"
L.PLUS_OFF_2 = "To fix a session that's over, use the Loot Tracker tab."
L.MINUS_TIP = "Take one piece of loot off %s"
L.NOT_IN_RAID = "You're not in a raid. Everyone shows here, by group, once you join one."
L.READING = "Reading the raid. If you're in a fight, names show when it ends."

-- Loot from other raids this week
L.OTHER = "+%d"
L.OTHER_TIP = "%s: %d from other raids this week"
L.OTHER_TIP_2 = "Click to see which raids."
L.PLAYER_TITLE = "%s: loot this week"
L.PLAYER_TIP = "Click to see what they got this week."
L.OTHER_TITLE = "%s: loot from other raids this week"

-- Totals
L.TOTALS = "Current Loot Totals"
L.NO_RUN = "No raid yet this week"
L.COL_PLAYER = "Player"
L.COL_SESSION = "Session"
L.COL_LAST_SESSION = "Last session"
L.COL_WEEK = "Week"
L.COL_OTHER = "Other"
L.COL_OTHER_LONG = "Other raids"
L.COL_CAME = "Sessions"
L.COL_LAST = "Last loot"
L.CAME = "%d of %d"
L.MORE = "%d more: see Loot Tracker"
L.SHOWN = "%d-%d of %d"
L.BENCHED = "Benched (%d)"
L.BENCHED_TITLE = "Benched"
L.BENCHED_TIP = "Benched players"
L.BENCHED_TIP_2 = "In this raid earlier this week, but not here now. Click to see them and their loot."
L.BENCH_BACK = "Back to the raid"

-- Loot Tracker tab
L.LIST_EMPTY = "Nobody to show yet. Your raid shows here once you're in one."
L.BENCH_EMPTY = "Nobody is benched."
L.PIECES = "%d pieces of loot"
L.PIECE = "1 piece of loot"
L.SESSIONS = "%d sessions"
L.SESSION = "1 session"

-- History
L.HISTORY = "History"
L.HISTORY_EMPTY = "Past weeks show here after the weekly reset."
L.TOP = "Top: %s (%d)"
L.VIEW = "View"
L.ALL_WEEKS = "All weeks"
L.PAST_WEEKS = "Past weeks"
L.BACK = "< Back"
L.COL_RAID = "Raid"
L.COL_LOOT = "Loot"
L.COL_TOP = "Most loot"
L.COL_WHEN = "When"
L.COL_ITEM = "Item"

-- The box at the bottom right
L.RESETS = "Weekly reset: %s"
L.LIVE = "Session %d, started %s"
L.NOT_LIVE = "Not raiding now"

-- Sharing with the other officers
L.SHARE_ON = "Shared with your guild's officers"
L.SHARE_OFF = "Not shared: that needs officer chat"
L.SHARE_NO_GUILD = "Not shared: you're not in a guild"
L.SHARE_WAIT = "Officer sharing: not confirmed yet"
L.SHARE_TEST = "Test raid: nothing is shared"

-- Minimap button and commands
L.MINIMAP_TIP = "Click to open. Drag to move."
L.MINIMAP_ON = "Minimap button shown."
L.MINIMAP_OFF = "Minimap button hidden. /ynmloot minimap brings it back."
L.POSITION_RESET = "Window back in the middle of the screen."
L.NO_ERRORS = "No errors saved."
L.HELP = "/ynmloot opens the window. /ynmloot minimap shows or hides the minimap button, /ynmloot center puts the window back in the middle, /ynmloot errors lists saved errors."
