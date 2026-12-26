# YNM Loot Tracker

A small **WoW Forever** addon for raid leaders and officers: everyone in your raid with a **+1** button
next to their name, so you can see who's had loot this week and who hasn't. Made for the guild that
[Yeah Nah Mate](https://github.com/zacslip/yeahnahmate) comes from; it works for any raid and doesn't
need Yeah Nah Mate.

Open it with `/ynmloot` or the minimap button.

- **Roster**: the raid by group, straight from the game's raid screen (20 or 40 players). Once you're
  inside the raid, click **+1** when someone gets a piece of loot. One click is one piece, whatever the
  item is.
- **New loot**: when someone in the raid receives an epic, a small window shows the item and who got it.
  Click **+1** to count it, click the name first if it went to someone else, or **X** to skip it. It's on
  the **New Loot** tab too, and the window can be turned off in **Settings**.
- **Week and Session**: everyone's count for this raid lockout, and for the raiding you're doing now.
- **+n**: loot from the week's other raids, each counted on its own. Click it to see which raids.
- **Benched**: people who were in this raid earlier this week but aren't here now, and their loot.
- **Loot Tracker**: the full list for each of the week's raids, and **-1** for a wrong click.
- **History**: every past week. The count starts again by itself at the game's weekly reset.

- **Shared with the other officers**: raids run by another officer count in the **+n** too, whoever gave
  the loot. Two officers in one raid keep one count together.

The totals are saved on your own PC. Raids with loot counted in them (who was there, who got what, who
clicked) are shared with your guild's officers who have the addon, over hidden addon messages on the
officer channel. Nobody else is sent anything. The addon posts nothing in chat and
never counts loot by itself: only your clicks do.

## How it's made

Designed, tested and run by zacslip for a real guild. Most of the code was written with Claude
(Anthropic's AI) in [Claude Code](https://claude.com/claude-code); commits made that way end with a
`Co-Authored-By: Claude` line.

Setup, tests and the rules every change keeps: [CONTRIBUTING.md](CONTRIBUTING.md). What changed in each
version: [CHANGELOG.md](CHANGELOG.md). MIT licence, see [LICENSE](LICENSE).
