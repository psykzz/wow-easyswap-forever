# Easy Swap Forever

Queue equipment swaps through WoW's native interface while in combat.
Easy Swap Forever does not create replacement frames or item buttons.

## Features

- Queues armor selections from the character panel's native item flyout.
- Queues equippable gear right-clicked in the bags.
- Queues item actions triggered from action-bar buttons.
- Leaves weapons, shields, and off-hand swaps on the game's native immediate
  combat-safe path.
- Applies a queued swap as soon as combat ends and the item is available.
- Waits safely while items are locked, the player is casting, or the cursor is
  holding something.
- Preserves merchant, bank, mail, auction, trade, and item-upgrade behavior.

## Requirements

- World of Warcraft: Forever
- No addon libraries or SavedVariables are required.

## Installation

1. Download the latest release zip.
2. Extract it so the result is
   `World of Warcraft\_forever_\Interface\AddOns\EasySwapForever`.
3. Confirm that `EasySwapForever.toc` is directly inside that folder.
4. Restart WoW or run `/reload`.

## Usage

Use the character panel's normal Alt-hover flyout, right-click equipment in
your bags, or activate an equipment item on an action bar. If normal armor
cannot be changed during combat, the request is queued until combat ends.

Commands:

- `/easyswap` or `/esf` - show queue status.
- `/esf now` - retry queued swaps immediately when permitted.
- `/esf clear` or `/esf cancel` - discard queued swaps.

## Development

Lua 5.1 is required for local checks:

```text
luac5.1 -p EasySwapForever.lua
luacheck EasySwapForever.lua
```

After loading in-game, exercise character-panel, bag, and action-bar swaps in
combat, run `/reload`, and check BugSack/BugGrabber for errors. Push a `v*` tag
to create a GitHub release and upload the package to CurseForge.

The release workflow expects a repository Actions secret named `CF_API_KEY` or
`CURSEFORGE_API_TOKEN`. GitHub secrets cannot be read or copied from another
repository, so the token must be added once to this repository.

## License

[MIT](LICENSE)
