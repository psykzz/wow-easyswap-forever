# Addon development conventions

- Target WoW Forever by default. Confirm the current interface number and APIs
  against the installed client before claiming compatibility.
- Keep the installed addon folder name and `.toc` filename identical. List Lua
  files in the `.toc` in dependency order.
- Keep the addon frame-free. Hook Blizzard UI behavior instead of creating
  replacement interface elements unless the feature explicitly requires one.
- Use only libraries and persistent state the addon actually needs.
- Never wrap protected Blizzard APIs on paths used by secure action buttons.
- Run Lua 5.1 syntax and Luacheck before release, then reload in-game and check
  BugSack/BugGrabber for protected-action and Lua errors.
- Update supported-client, installation, and command documentation whenever
  behavior changes.
