# CurseForge listing

Project ID: `1860030`

## One-line summary

Queue native character-panel, bag, and action-bar equipment swaps during combat, then equip as soon as combat ends.

## Description

# Easy Swap Forever

**Swap gear naturally, even when combat gets in the way.**

Easy Swap Forever fixes the combat lockout for normal equipment changes without
replacing Blizzard's interface. Use the character panel's equipment flyout,
right-click gear in your bags, or activate an equipment item from your action
bar. If WoW blocks the swap during combat, Easy Swap Forever remembers it and
equips it as soon as combat ends.

## Features

- **Native interface:** Uses the original character panel, bags, and action
  bars. No extra window or item buttons.
- **Character-panel queue:** Select armor from the normal Alt-hover equipment
  flyout during combat and it swaps after combat.
- **Bag-item queue:** Right-click equippable armor in your bags during combat
  and it equips when the swap is allowed.
- **Action-bar queue:** Equipment items on action bars use the same queue.
- **Immediate weapon swaps:** Weapons, shields, and off-hand items retain
  Blizzard's normal combat-safe behavior.
- **Safe retries:** Waits while an item is locked, the player is casting, or
  the cursor is holding an item.
- **No extra setup:** No libraries, profiles, SavedVariables, or configuration
  panel.

## How it works

1. Use equipment normally while in combat.
2. If the game blocks the armor swap, Easy Swap Forever queues that request.
3. When combat ends, the addon retries the native equipment action.

Only the newest request for each slot is kept, so a changed decision never
replays older gear.

## Commands

| Command | Action |
| --- | --- |
| `/easyswap` or `/esf` | Show queued swap status |
| `/esf now` | Retry permitted queued swaps immediately |
| `/esf clear` | Cancel all queued swaps |
| `/esf cancel` | Cancel all queued swaps |

## Compatibility

Built for **World of Warcraft: Forever**.

Easy Swap Forever deliberately does not add replacement bag or character
frames. It hooks the native equipment paths and preserves normal merchant,
bank, mail, auction, trade, and item-upgrade interactions.

## Source

[GitHub: psykzz/wow-easyswap-forever](https://github.com/psykzz/wow-easyswap-forever)

## Asset

Upload `.github/branding/easyswap-forever-logo.png` as the project logo.
