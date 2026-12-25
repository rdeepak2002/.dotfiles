---
name: keep-awake
description: Keep this Omarchy laptop running with the lid closed, including on battery, and stop its idle lock and screensaver. Use when the user asks to keep the computer or screen awake, stop it sleeping, or let a long task finish with the lid closed, and to turn that off or check it. Triggers - keep awake, stay awake, don't sleep, lid closed, clamshell, caffeinate.
---

# Keep awake

Run the script next to this file:

```bash
~/.agents/skills/keep-awake/keep-awake.sh on 4h       # or 30m, or forever; default 4h
~/.agents/skills/keep-awake/keep-awake.sh off
~/.agents/skills/keep-awake/keep-awake.sh status
```

- Turn it on only when the user asks. Use the time they give, or the default. Use `forever` only if they ask for no limit.
- If you turned it on for one task, turn it off when that task ends.
- It keeps going after the agent exits, needs no `sudo`, and stops by itself at 15% battery.
- Tell the user when it ends, and not to put the closed laptop in a bag while it is on, because it can overheat.
- The laptop's own screen still turns off when the lid closes. External monitors stay on.
- Closing the lid with no external monitor still locks the session, but programs keep running.
- Turning it off with the lid closed and no power lets the laptop go to sleep.
- The user can still put it to sleep from the menu.
