# Demonpact: Clarice QoL (Quality of Life)

An unofficial mod for *Demonpact: Clarice*. **Its main goal is to rework the secret code system
and streamline the gameplay with several improvements to the user experience,
without changing the battles, the story or the characters.**

You need your own copy of the game: this repository holds only the mod and
contains no game files, apart from the game's text inside `Languages/`.

- [Features](#features)
- [Install](#install)
- [Compile](#compile)
- [Development](#development)

## Features

### Reworked secret code system

Codes you find are saved, so you can toggle them on in a new game instead of
writing them down. You can still type any code, now with your keyboard.


#### Support to Keyboard for typing for secret codes  manually

### Languages

Pick a language under **Language** on the title screen. The packs for English,
French, Italian, German, Spanish, Japanese and Portuguese are in
[`Languages/`](Languages/); text not yet translated shows in English.
A language appears in the menu once it has at least one translated line. To help
translate or to add a language, see
[the translator guide](Languages/CONTRIBUTING.md).

### Enemy status box

In battle, hover over an enemy to see its states, buffs and debuffs.

### Text skipping

Hold **Esc** or **C** to skip through conversations without skipping choices. It
stops at messages you have never seen. This works in battle too. A new game says so in green, the first five times.

### More save slots

33 save slots instead of 16.

### Bigger item stacks

Up to 999 of each item.

### Conversation log

Press **L** for conversation logs

### Enemy HP
**This section spoils the name of late characters**

Some party members also see the enemy's remaining HP in the enemy status box:

| Who | Sees the HP of |
|---|---|
| Abby, Bob | monsters |
| Suzan, George | humans |


### Endings list

The title screen gets an **Endings** list once you have reached one.

### Teleport shortcut

Press **T + P** together on the map to use Yui's teleport, once she has learned
it.

### Caps Lock dash

With **Caps Lock** on you always dash.

### Mature theme warning

The warning appears only until you first reach the code prompt.


### Mouse controls

Left click confirms, right click cancels. On the map, click to walk, or click a
person or object to use it.

### New secret code: naKAMA (recruits most of the game's characters)

Type `naKAMA` on a new game to have most characters join (all but Save-chan, Julia and
Clarice, who force endings, and Nell). It is not in the base
game, so it asks before doing anything.

## Install

1. Close the game.
2. Download `demonpact-mod-windows.exe` or `demonpact-mod-linux` from the
   Releases page, or [compile it](#compile).
3. Put it in the game folder. In Steam: right click the game, **Manage**,
   **Browse local files**.
4. Run it and choose **Install**.

On Linux, keep running the game through Proton, and start the installer from a
terminal in the game folder:

```sh
chmod +x demonpact-mod-linux
./demonpact-mod-linux
```

You can also run it from anywhere with
`demonpact-mod install --game "path/to/game"`.

It also puts a `Languages` folder in the game folder. Updating replaces the
shipped language files, so keep a copy of any you edited.

The installer keeps your original game as `Game.rgss3a.before-mod`. It changes
nothing if your game version differs from the one the mod was made for, or if
another mod uses the same script slots. Run it again to update the mod.

### Uninstall

Run the installer and choose **Uninstall**.

- Saves in slots 17 to 33 don't show without the mod.
- A stack above 99 drops to 99 the next time you gain or lose that item.
- `SeenMessages.dat` in the game folder remembers the messages you have seen.
- `SecretCodes.rvdata2` in the game folder holds your discovered codes and
  endings. It stays after uninstalling; delete it to forget them.

## Compile

You need [Go](https://go.dev/dl/) 1.22 or newer. 

Linux or macOS, which builds the Windows and Linux programs into `dist/`:

```sh
./build.sh
```

Windows (PowerShell):

```powershell
go build -o demonpact-mod-windows.exe .
```

## Development

| Path | What it holds |
|---|---|
| `mod/121_languages.rb` | Translation and the Language menu |
| `mod/128_mouse.rb` | Mouse support, the enemy box and item stacks |
| `mod/129_codes_and_extras.rb` | Secret codes, endings, teleport and save slots |
| `mod/130_walk.rb` | Click to walk and Caps Lock dash |
| `main.go` | Starts the installer |
| `installer/` | The installer, which puts those scripts into `Game.rgss3a`, and its tests |
| `tests/` | Ruby tests for the mod |
| `Languages/` | One folder per language, for translating the game |
| `tools/lang/` | Writes the language files from your unpacked game |
| `tools/unpack.py` | Unpacks your copy of the game |


The installer's tests run with `go test ./...`. The mod's tests need Ruby with
minitest, and most also need an unpacked copy of your **unmodded** game:

```sh
python3 -I tools/unpack.py "path/to/Game.rgss3a" game
DEMONPACT_GAME="$PWD/game" ./test.sh
```

If you have already installed the mod, unpack `Game.rgss3a.before-mod` instead.
The `game` folder is ignored by git. Never commit it.

After a game or mod update, this adds the new texts and keeps the translations:

```sh
ruby tools/lang/extract.rb game/Data game/Scripts Languages
```
