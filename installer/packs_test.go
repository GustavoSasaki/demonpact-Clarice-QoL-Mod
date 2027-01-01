package installer

import (
	"os"
	"path/filepath"
	"testing"
	"testing/fstest"
)

var testPacks = fstest.MapFS{
	"es/info.txt":  {Data: []byte("name\tEspañol\n")},
	"es/menus.txt": {Data: []byte("menu")},
}

func TestInstallCopiesTheLanguagePacksAndUninstallRemovesThem(t *testing.T) {
	dir, v := makeGame(t, "engine", "placeholder", "")
	if out, code := runWith([]string{"install", "--game", dir}, "", t.TempDir(), v); code != 0 {
		t.Fatal(out)
	}
	if read(t, dir, "Languages/es/menus.txt") != "menu" {
		t.Fatal("pack not copied")
	}
	own := filepath.Join(dir, "Languages", "nl", "info.txt")
	os.MkdirAll(filepath.Dir(own), 0o755)
	os.WriteFile(own, []byte("mine"), 0o644)
	if out, code := runWith([]string{"uninstall", "--game", dir}, "", t.TempDir(), v); code != 0 {
		t.Fatal(out)
	}
	if _, err := os.Stat(filepath.Join(dir, "Languages", "es")); !os.IsNotExist(err) {
		t.Fatal("shipped pack left behind")
	}
	if read(t, dir, "Languages/nl/info.txt") != "mine" {
		t.Fatal("the player's own pack was removed")
	}
}

// A new version of the mod may fill one slot more than the installed one.
func TestAnInstallWithFewerSlotsCanBeUpdated(t *testing.T) {
	dir, newer := makeGame(t, "engine", "placeholder", "")
	older, err := versionOf(fakeScripts("engine", "placeholder", ""), []int{2})
	if err != nil {
		t.Fatal(err)
	}
	if err := install(dir, map[int][]byte{2: testMod[2]}, older); err != nil {
		t.Fatal(err)
	}
	if err := install(dir, testMod, newer); err != nil {
		t.Fatal(err)
	}
	if installed(t, dir)[1] != "mouse" {
		t.Fatal("new slot not filled")
	}
}
