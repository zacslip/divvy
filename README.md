# G-Swag

A small **WoW Forever** addon for a guild's raid leaders and officers: who has had raid loot this week, what
they got, and every week before. Each character has one lockout per raid per week, so loot belongs to a
player, a raid and a week, whichever officer ran it.

Open it with `/gswag` or the minimap button.

- **Raid**: the raid you're in, by group, with the items everyone has had from it this week, or **No loot
  yet**. The list at the top picks another of the week's raids, yours or another officer's.
- **+1** beside a name counts a piece of loot. If there's unassigned loot it asks which item they got, or
  counts one without an item.
- **-1**: hold Shift and every +1 becomes a -1. Alt or Ctrl instead, in **Settings**.
- **Unassigned loot**: when someone in the raid receives an epic, a small window shows it. **+1** counts it
  for them, **Someone else** picks who got it, **X** leaves it out. The Raid tab has the same list.
- **+n other**: loot from the week's other raids.
- **Benched**: people who were in this raid earlier this week but aren't here now.
- **Click an item** to move it to someone else, mark it offspec (shown, not counted) or remove it.
- **History**: everyone from every officer's raids, a week at a time, with a column per raid. Click a name
  for everything that player has had. A new week starts by itself at the game's weekly reset.

It's saved on your own PC. Raids you've pulled a boss in or counted loot in (who was there, what they
received, who counted it) are shared with your guild's officers who have the addon, over hidden addon
messages on the officer channel. Nobody else is sent anything. The addon posts nothing in chat and never
counts loot by itself: only your clicks do.

## How it's made

Designed, tested and run by zacslip for a real guild. Most of the code was written with Claude
(Anthropic's AI) in [Claude Code](https://claude.com/claude-code); commits made that way end with a
`Co-Authored-By: Claude` line.

Setup, tests and the rules every change keeps: [CONTRIBUTING.md](CONTRIBUTING.md). What changed in each
version: [CHANGELOG.md](CHANGELOG.md). MIT licence, see [LICENSE](LICENSE).
