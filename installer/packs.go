package installer

import (
	"io/fs"
	"os"
	"path"
	"path/filepath"
)

// The folder of language packs, next to the game's archive.
const packsName = "Languages"

// installPacks writes the shipped language packs, replacing older copies.
func installPacks(dir string, packs fs.FS) error {
	return fs.WalkDir(packs, ".", func(name string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() {
			return err
		}
		data, err := fs.ReadFile(packs, name)
		if err != nil {
			return err
		}
		target := filepath.Join(dir, packsName, filepath.FromSlash(name))
		if err := os.MkdirAll(filepath.Dir(target), 0o755); err != nil {
			return err
		}
		return write(target, data)
	})
}

// removePacks deletes the shipped files only, then any folder left empty.
func removePacks(dir string, packs fs.FS) error {
	root := filepath.Join(dir, packsName)
	err := fs.WalkDir(packs, ".", func(name string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() {
			return err
		}
		err = os.Remove(filepath.Join(root, filepath.FromSlash(name)))
		if os.IsNotExist(err) {
			return nil
		}
		os.Remove(filepath.Join(root, path.Dir(name))) // fails unless empty
		return err
	})
	os.Remove(root)
	return err
}
