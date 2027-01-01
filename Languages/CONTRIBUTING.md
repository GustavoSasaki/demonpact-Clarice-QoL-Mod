# Translating the game

Each folder here is one language. Open any `.txt` file in a text editor or
spreadsheet program. Each line has three parts, separated by Tabs:

    ID	English	Translation

- Write only in the third part. Leave the ID and the English as they are.
- An empty translation shows the English in game.
- `<br>` is a line break. Long lines wrap by themselves, so write sentences
  normally.
- Keep codes such as `\C[3]`, `\C[0]`, `\N[1]`, `\G` and `%s`. They set colours
  and fill in names and numbers.
- Keep character names, and the words a player types as secret codes.
- Lines starting with `#` are notes saying where the text appears.
- Save as UTF-8.

## Adding a language

1. Copy `en` to a new folder, such as `nl`.
2. In its `info.txt`, set `name` to the language's own name.
3. If the game's font can't draw the language (Chinese and Korean, for
   example), add a `.ttf` font to the game's `Fonts/` folder and put the font's
   name after `font` in `info.txt`.

## Sending your work

Check your files first, then open a pull request:

    ruby tools/lang/check.rb

To see your translation in game, copy `Languages/` into the game folder and pick
it under **Language** on the title screen.
