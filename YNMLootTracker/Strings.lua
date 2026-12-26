-- Every piece of text the player reads.
local ADDON, ns = ...

local L = {}
ns.L = L

L.ADDON = "YNM Loot Tracker"
L.TITLE = "Raid Loot Tracker"

-- Tabs
L.TAB_ROSTER = "Roster"
L.TAB_LOOT = "Loot Tracker"

-- Roster
L.GROUP = "Group %d"
L.PLUS = "+1"
L.MINUS = "-1"
L.PLUS_TIP = "One piece of loot for %s"
L.PLUS_TIP_2 = "Clicked by mistake? Take it off on the Loot Tracker tab."
L.MINUS_TIP = "Take one piece of loot off %s"
L.NOT_IN_RAID = "You're not in a raid. Everyone shows here, by group, once you join one."
L.READING = "Reading the raid. If you're in a fight, names show when it ends."

-- Current totals
L.TOTALS = "Current Loot Totals"
L.SINCE = "Since %s"
L.NO_LOOT = "No loot given out yet"
L.COL_PLAYER = "Player"
L.COL_LOOT = "Loot"
L.COL_LAST = "Last loot"
L.MORE = "%d more: see Loot Tracker"
L.SHOWN = "%d-%d of %d"

-- Loot Tracker tab
L.LIST_CURRENT = "This week"
L.LIST_EMPTY = "Nobody has loot yet. Click +1 next to a name on the Roster tab."
L.PIECES = "%d pieces of loot"
L.PIECE = "1 piece of loot"

-- History
L.HISTORY = "History"
L.HISTORY_EMPTY = "Past weeks show here after a reset."
L.TOP = "Top: %s (%d)"
L.VIEW = "View"
L.ALL_WEEKS = "All weeks"
L.PAST_WEEKS = "Past weeks"
L.BACK = "< Back"
L.COL_WEEK = "Week"
L.COL_TOP = "Most loot"

-- Reset
L.RESET = "Reset Week"
L.RESET_SURE = "Click again to reset"
L.RESET_TIP = "Saves this week's totals in History, then starts everyone at zero."

-- Minimap button and commands
L.MINIMAP_TIP = "Click to open. Drag to move."
L.MINIMAP_ON = "Minimap button shown."
L.MINIMAP_OFF = "Minimap button hidden. /ynmloot minimap brings it back."
L.POSITION_RESET = "Window back in the middle of the screen."
L.NO_ERRORS = "No errors saved."
L.HELP = "/ynmloot opens the window. /ynmloot minimap shows or hides the minimap button, /ynmloot center puts the window back in the middle, /ynmloot errors lists saved errors."
