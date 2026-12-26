# Contributing to G-Swag

You need Python 3.10+ and git. The tests run the addon in a fake WoW, so the game isn't needed for them.

```
pip install lupa
python tests/run.py        # every test
python tools/install.py    # tests, then copies the addon into the game (see the top of the file)
```

A copy installed from source has extra buttons under the window: **Test raid: 20**, **Test raid: 40**, **Fake
loot**, **Loot window** and **Test raid off**. They show a made-up raid with its own loot, kept apart from the
real lists and never shared. The CurseForge build leaves them out (`Dev.lua`).

## Files

| File | What it does |
|---|---|
| `Strings.lua` | Every piece of text the player reads. |
| `Core.lua` | Saved data, events, the error catcher, `/gswag`. |
| `Names.lua` | One name per player ("First Surname"), however the game writes it. |
| `Loot.lua` | Who got what: weeks, raids, and every change (give, take off, offspec, skip). |
| `Group.lua` | Who's in the raid and in which group. |
| `Session.lua` | Notices raiding: starts and extends sessions, reads the lockout ID. |
| `Share.lua` | Shares raids between officers. The only file that sends or receives. |
| `Drops.lua` | Reads the game's loot lines into the unassigned loot. |
| `UI/Widgets.lua` | The shared pieces: buttons, item icons, class names. |
| `UI/Menus.lua` | The small menus: which item, take which off, fix, pick a player. |
| `UI/Raid.lua`, `UI/History.lua`, `UI/Settings.lua` | The pages. |
| `UI/Drops.lua` | The loot window. |
| `UI/Window.lua`, `UI/Minimap.lua` | The main window and the minimap button. |
| `Dev.lua` | The test raids. |

## The rules

From Blizzard's [UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534)
and what WoW Forever allows. `tests/test_rules.lua` checks most of them.

- **No automation.** Only the player's own click adds, removes or resets loot. No chat lines.
- **No workarounds.** If the game blocks or hides something, we go without it.
- **Free and readable.** Plain Lua, no adverts or donation asks in game.
- **Player data stays with the officers.** `Share.lua` sends to the guild's officer channel and nowhere else.
- **Never touch Blizzard's globals or panels**: no `UISpecialFrames`, no `ShowUIPanel` / `HideUIPanel`,
  no hooks, no game pop-ups, no combat log.
- **Secret values**: in a fight the game hides some answers (names too), and even comparing one is an
  error. Read everything through `ns.Public(value, type)` or `ns.IsTrue(value)`, and test it with
  `Secret()` from `tests/wow_stub.lua`.
- **Players are "First Surname"** on Forever: always go through `Names.lua`.
- **Take game facts from Forever itself**, not from Classic. Its raids can have 40 players.
- **Plain English** for everything the player reads, all of it in `Strings.lua`.
- LF line endings. Made-up names only in tests.

Changes to `main` come through pull requests with a test and passing checks. AI tools are welcome on the
same terms as any other: understand the change, test it, and say you used one.

Releases are tagged `vX.Y.Z` by the maintainer; the Package workflow builds the zip and uploads it to
CurseForge.
