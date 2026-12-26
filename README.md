# YNM Loot Tracker

A small **WoW Forever** addon for raid leaders and officers: everyone in your raid with a **+1** button
next to their name, so you can see who's had loot this week and who hasn't. Made for the guild that
[Yeah Nah Mate](https://github.com/zacslip/yeahnahmate) comes from; it works for any raid and doesn't
need Yeah Nah Mate.

Open it with `/ynmloot` or the minimap button.

- **Roster**: the raid by group, straight from the game's raid screen (20 or 40 players). Click **+1**
  when someone gets a piece of loot. One click is one piece, whatever the item is.
- **Current Loot Totals**: this week's count, most loot first.
- **Loot Tracker**: the full list with when each player last got something, and **-1** for a wrong click.
- **Reset Week**: saves the week in History and starts everyone at zero. It never resets by itself.
- **History**: every past week.

The totals are saved on your own PC. The addon sends nothing to other players, posts nothing in chat and
adds nothing by itself: only your clicks count.

## How it's made

Designed, tested and run by zacslip for a real guild. Most of the code was written with Claude
(Anthropic's AI) in [Claude Code](https://claude.com/claude-code); commits made that way end with a
`Co-Authored-By: Claude` line.

Setup, tests and the rules every change keeps: [CONTRIBUTING.md](CONTRIBUTING.md). What changed in each
version: [CHANGELOG.md](CHANGELOG.md). MIT licence, see [LICENSE](LICENSE).
