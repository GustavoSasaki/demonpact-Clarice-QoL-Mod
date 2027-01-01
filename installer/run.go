// Package installer adds the mod's scripts to a player's own copy of the game.
package installer

import (
	"bufio"
	"fmt"
	"io"
	"io/fs"
	"os"
	"path/filepath"
	"strings"
)

const usage = `Usage: demonpact-mod [install|uninstall] [--game FOLDER]
Run it with no arguments for a menu. FOLDER is where Game.rgss3a is.`

// findGame picks the first folder that holds the game.
func findGame(candidates []string) (string, error) {
	for _, dir := range candidates {
		if _, err := os.Stat(filepath.Join(dir, archiveName)); err == nil {
			return dir, nil
		}
	}
	return "", fmt.Errorf("%s was not found. Put this program in the game folder "+
		"(Steam: right click the game, Manage, Browse local files) and run it again", archiveName)
}

func run(args []string, in io.Reader, out io.Writer, here []string, mod map[int][]byte, packs fs.FS, want version) int {
	command, menu := "", len(args) == 0
	for i := 0; i < len(args); i++ {
		switch {
		case args[i] == "--game" && i+1 < len(args):
			i++
			here = []string{args[i]}
		case command == "" && (args[i] == "install" || args[i] == "uninstall"):
			command = args[i]
		default:
			fmt.Fprintln(out, usage)
			return 2
		}
	}
	lines := bufio.NewReader(in)
	if menu {
		fmt.Fprint(out, "Demonpact: Clarice mod\n\n  1) Install or update\n  2) Uninstall\n\nType 1 or 2 and press Enter: ")
		answer, _ := lines.ReadString('\n')
		command = map[string]string{"1": "install", "2": "uninstall"}[strings.TrimSpace(answer)]
		defer func() {
			fmt.Fprint(out, "\nPress Enter to close.")
			lines.ReadString('\n')
		}()
	}
	if command == "" {
		fmt.Fprintln(out, "Nothing was changed.\n"+usage)
		return 2
	}
	dir, err := findGame(here)
	if err == nil && command == "install" {
		if err = install(dir, mod, want); err == nil {
			err = installPacks(dir, packs)
		}
	} else if err == nil {
		if err = uninstall(dir, want); err == nil {
			err = removePacks(dir, packs)
		}
	}
	if err != nil {
		fmt.Fprintf(out, "\nCould not %s: %v.\n(game folder: %s)\n", command, err, strings.Join(here, " or "))
		return 1
	}
	fmt.Fprintf(out, "\nDone: the mod was %sed in %s\n", command, dir)
	return 0
}

// Main runs the installer for the given scripts, keyed by script slot.
func Main(mod map[int][]byte, packs fs.FS) {
	var here []string
	if program, err := os.Executable(); err == nil {
		here = append(here, filepath.Dir(program))
	}
	if working, err := os.Getwd(); err == nil {
		here = append(here, working)
	}
	os.Exit(run(os.Args[1:], os.Stdin, os.Stdout, here, mod, packs, knownVersion))
}
