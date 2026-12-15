# Roblox Admin Panel

A standalone Roblox Studio administration system for experiences you own or are authorized to manage.

## Features

- Dark-themed admin GUI with searchable player selection
- Fly/unfly, vanish/unvanish, freeze/unfreeze, shield/unshield
- Heal, kill, respawn, bring, go to, kick and clear effects
- Server-side authorization, command validation, rate limits and logging
- Character lifecycle cleanup and protection against kicking other administrators

## Installation

1. Create a Script named AdminServer in ServerScriptService and paste the contents of [AdminServer.server.lua](src/AdminServer.server.lua).
2. Create a LocalScript named AdminClient in StarterPlayer > StarterPlayerScripts and paste the contents of [AdminClient.client.lua](src/AdminClient.client.lua).
3. Configure ADMIN_USER_IDS in the server script with your numeric Roblox User ID:

```lua
local ADMIN_USER_IDS = {
    [123456789] = true,
}
```

Replace the example ID with your own. The owner of a personally owned experience is authorized by default.

4. Play-test the experience and press F4 or click the Admin button.

## Flight controls

| Key | Action |
| --- | --- |
| WASD | Camera-relative movement |
| Space | Ascend |
| Left Ctrl | Descend |
| Left Shift | Speed boost |
| F4 | Toggle panel |

Normal flight speed is 55 studs/second; boosted speed is 100 studs/second. Touch and gamepad controls are included.

## Security and testing

All administrator commands must be authorized by the server. Do not replace the server permission check with client-side authorization. No external dependencies are required.

The scripts have not yet been runtime-tested in Roblox Studio. Test with multiple players, including an unauthorized client, before deploying. Vanish does not hide the player from the player list. Shield uses Roblox ForceField protection rather than universal invincibility.
