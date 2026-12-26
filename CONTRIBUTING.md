# Contributing to YNM Loot Tracker

You need Python 3.10+ and git. The tests run the addon in a fake WoW, so the game isn't needed for them.

```
pip install lupa
python tests/run.py        # every test
python tools/install.py    # tests, then copies the addon into the game (see the top of the file)
```

A copy installed from source has three extra buttons above the window: **Test raid: 20**, **Test raid:
40** and **Test raid off**. They show a made-up raid with its own loot, kept apart from the real totals.
The CurseForge build leaves them out (`Dev.lua`).

## Files

| File | What it does |
|---|---|
| `Strings.lua` | Every piece of text the player reads. |
| `Core.lua` | Saved data, events, the error catcher, `/ynmloot`. |
| `Names.lua` | One name per player ("First Surname"), however the game writes it. |
| `Loot.lua` | The count: weeks, sessions, each raid's run, +1 and -1. |
| `Group.lua` | Who's in the raid and in which group. |
| `Session.lua` | Notices raiding: starts and extends sessions, reads the lockout ID. |
| `Share.lua` | Shares counts between officers. The only file that sends or receives. |
| `Drops.lua` | Loot waiting to be counted, read from the game's loot lines. |
| `UI/` | The window (`Window.lua`), the Loot Tracker tab (`Lists.lua`), the minimap button. |
| `Dev.lua` | The test raids. |

## The rules

From Blizzard's [UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534)
and what WoW Forever allows. `tests/test_rules.lua` checks most of them.

- **No automation.** Only the player's own click adds, removes or resets loot. No chat lines.
- **No workarounds.** If the game blocks or hides something, we go without it.
- **Free and readable.** Plain Lua, no adverts or donation asks in game.
- **Player data stays put.** Nothing is sent to anyone.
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
