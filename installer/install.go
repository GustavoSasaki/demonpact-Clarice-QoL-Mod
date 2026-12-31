package installer

import (
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"path/filepath"
	"slices"
)

const (
	archiveName = "Game.rgss3a"
	backupName  = "Game.rgss3a.before-mod"
	scriptsName = `Data\Scripts.rvdata2`
	modMarker   = "# Secret code remake"
)

// version identifies the game build the mod was made for.
type version struct {
	rest  string // hash of every script outside the mod's slots
	free  string // hash of what those slots held originally
	slots []int
}

type state int

const (
	unknown state = iota
	clean
	modded
)

type game struct {
	raw     []byte
	archive *archive
	scripts int // index of the script file's entry
	state   state
}

func versionOf(scripts []byte, slots []int) (version, error) {
	parsed, err := parseScripts(scripts)
	if err != nil {
		return version{}, err
	}
	rest, free := sha256.New(), sha256.New()
	for i, s := range parsed {
		h := rest
		if slices.Contains(slots, i) {
			h = free
		}
		fmt.Fprintf(h, "%d:%d:", i, len(s.code))
		h.Write(s.code)
	}
	return version{
		rest:  hex.EncodeToString(rest.Sum(nil)),
		free:  hex.EncodeToString(free.Sum(nil)),
		slots: slots,
	}, nil
}

func load(path string, want version) (*game, error) {
	raw, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	a, err := parseArchive(raw)
	if err != nil {
		return nil, err
	}
	g := &game{raw: raw, archive: a}
	g.scripts = slices.IndexFunc(a.entries, func(e entry) bool {
		return string(e.name) == scriptsName
	})
	if g.scripts < 0 {
		return nil, errScripts
	}
	data := a.entries[g.scripts].data
	got, err := versionOf(data, want.slots)
	if err != nil {
		return nil, err
	}
	if got.rest != want.rest {
		return g, nil
	}
	if got.free == want.free {
		g.state = clean
		return g, nil
	}
	parsed, _ := parseScripts(data)
	for _, slot := range want.slots {
		if slot < len(parsed) && bytes.Contains(parsed[slot].code, []byte(modMarker)) {
			g.state = modded
		}
	}
	return g, nil
}

func current(dir string, want version) (*game, error) {
	g, err := load(filepath.Join(dir, archiveName), want)
	if errors.Is(err, fs.ErrNotExist) {
		return nil, fmt.Errorf("%s was not found in %s", archiveName, dir)
	}
	return g, err
}

func backup(dir string, want version) (*game, error) {
	g, err := load(filepath.Join(dir, backupName), want)
	if err != nil || g.state != clean {
		return nil, fmt.Errorf("the original game is needed, but %s is missing or damaged.\n"+
			"Restore the game with Steam's \"Verify integrity of game files\" and try again", backupName)
	}
	return g, nil
}

// write replaces a file in one step, so a failure can't leave half of it.
func write(path string, data []byte) error {
	temp := path + ".tmp"
	if err := os.WriteFile(temp, data, 0o644); err != nil {
		return err
	}
	if err := os.Rename(temp, path); err != nil {
		os.Remove(temp)
		return fmt.Errorf("could not replace %s (is the game still running?): %w", filepath.Base(path), err)
	}
	return nil
}

var errUnknown = errors.New("this is not the game version the mod was made for, " +
	"or another mod uses the same script slots. Nothing was changed")

func install(dir string, mod map[int][]byte, want version) error {
	g, err := current(dir, want)
	if err != nil {
		return err
	}
	switch g.state {
	case unknown:
		return errUnknown
	case clean:
		if err := write(filepath.Join(dir, backupName), g.raw); err != nil {
			return err
		}
	case modded: // an update: start again from the original
		if g, err = backup(dir, want); err != nil {
			return err
		}
	}
	scripts := &g.archive.entries[g.scripts]
	if scripts.data, err = replaceScripts(scripts.data, mod); err != nil {
		return err
	}
	return write(filepath.Join(dir, archiveName), g.archive.bytes())
}

var errNotInstalled = errors.New("the mod is not installed")

func uninstall(dir string, want version) error {
	g, err := current(dir, want)
	if err != nil {
		return err
	}
	switch g.state {
	case unknown:
		return errUnknown
	case clean:
		return errNotInstalled
	}
	original, err := backup(dir, want)
	if err != nil {
		return err
	}
	if err := write(filepath.Join(dir, archiveName), original.raw); err != nil {
		return err
	}
	return os.Remove(filepath.Join(dir, backupName))
}
