# Divvy

A small **WoW Forever** addon for a guild's raid leaders and officers: who has had raid loot this week, what
they got, and every week before. Each character has one lockout per raid per week, so loot belongs to a
player, a raid and a week.

Open it with `/divvy` or the minimap button. Right-click the button, or type `/divvy widget`, for a small window to leave up while you raid.

- **Raid**: the raid you're in, by group, with the items everyone has had from it this week, or **No loot
  yet**. The list at the top picks another of your raids this week.
- **+1** beside a name counts a piece of loot. If there's unassigned loot it asks which item they got, or
  counts one without an item.
- **-1**: hold Shift and every +1 becomes a -1. Alt or Ctrl instead, in **Settings**.
- **Unassigned loot**: when someone in the raid receives an epic, a small window shows it. **+1** counts it
  for them, **Someone else** picks who got it, **X** leaves it out. The Raid tab has the same list.
  Loot still unassigned at the weekly reset stays in the list of raids until it's given out.
- **Recycle bin**: what you left out with **X**, kept with its raid. **Restore** puts an item back in the unassigned
  loot. The button is on the Raid tab and the loot window, and on each week in History, when there's something in it.
- **+n other**: loot from your other raids this week.
- **Loot totals**: everyone from this week's raids, most loot first.
- **Benched**: people who were in this raid earlier this week but aren't here now.
- **Click an item** to move it to someone else, mark it offspec (it still counts) or remove it.
- **History**: everyone from your raids, a week at a time, with a column per raid:
  the items from that week and how many they've had from that raid all time, then the all-time total. Click a line
  for everything that player has had. A new week starts by itself at the game's weekly reset.

It shows your own raids only, and everything is saved on your own PC: nothing is sent to or received from
anyone. The addon posts nothing in chat and never counts loot by itself: only your clicks do.

## How it's made

Designed, tested and run by zacslip for a real guild. Most of the code was written with Claude
(Anthropic's AI) in [Claude Code](https://claude.com/claude-code); commits made that way end with a
`Co-Authored-By: Claude` line.

Setup, tests and the rules every change keeps: [CONTRIBUTING.md](CONTRIBUTING.md). What changed in each
version: [CHANGELOG.md](CHANGELOG.md). MIT licence, see [LICENSE](LICENSE).
