# UnboundXI addon for Ashita v4

Bring your FFXI character to UnboundXI, or save a backup on your PC.

## Is it safe?

- It only reads. It can't change your character, items or gil.
- It only works while it's loaded in your game.
- Nothing is uploaded unless you type `/unbound export`.
- It never asks for your game password. You sign in on our website with Discord.

## What gets uploaded

Your character's name, ID, jobs, skills, spells, items, gil, currencies, key items, quests, missions, appearance and location, and the address of the server you play on.

Your original character isn't touched.

## Install

1. Download `unboundxi-<version>.zip` from [Releases](../../releases/latest).
2. Drag the `unboundxi` folder from the ZIP into Ashita's `addons` folder.
3. In game, type `/addon load unboundxi`.

## Bring your character to UnboundXI

1. Follow the checklist on your screen.
2. When it says **Ready!**, type `/unbound export`.
3. Sign in on the page that opens, check your character and import it.

You can only import a character once.

## Save a backup

Type `/unbound backup` to save a local backup in case the server you play on ever shuts down. It goes in `config\unboundxi\backups` in your Ashita folder. Nothing is uploaded.

## Other commands

- `/unbound checklist` shows or hides the checklist.
- `/unbound cancel` stops an upload.

## License

[GPL-3.0](./LICENSE)
