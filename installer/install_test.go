package installer

import (
	"os"
	"path/filepath"
	"testing"
)

var testMod = map[int][]byte{1: []byte("mouse"), 2: []byte("# Secret code remake\nv1")}

// A made-up game: slot 0 is the engine, slots 1 and 2 are free for the mod.
func makeGame(t *testing.T, codes ...string) (string, version) {
	t.Helper()
	dir := t.TempDir()
	writeGame(t, dir, codes...)
	v, err := versionOf(fakeScripts("engine", "placeholder", ""), []int{1, 2})
	if err != nil {
		t.Fatal(err)
	}
	return dir, v
}

func writeGame(t *testing.T, dir string, codes ...string) {
	t.Helper()
	a := &archive{seed: 3, entries: []entry{
		{name: []byte(scriptsName), key: 9, data: fakeScripts(codes...)},
		{name: []byte(`Data\Actors.rvdata2`), key: 4, data: []byte("actors")},
	}}
	if err := os.WriteFile(filepath.Join(dir, archiveName), a.bytes(), 0o644); err != nil {
		t.Fatal(err)
	}
}

func read(t *testing.T, dir, name string) string {
	t.Helper()
	raw, err := os.ReadFile(filepath.Join(dir, name))
	if err != nil {
		t.Fatal(err)
	}
	return string(raw)
}

func installed(t *testing.T, dir string) []string {
	t.Helper()
	a, err := parseArchive([]byte(read(t, dir, archiveName)))
	if err != nil {
		t.Fatal(err)
	}
	return codesOf(t, a.entries[0].data)
}

func TestInstallPatchesAndKeepsABackup(t *testing.T) {
	dir, v := makeGame(t, "engine", "placeholder", "")
	original := read(t, dir, archiveName)
	if err := install(dir, testMod, v); err != nil {
		t.Fatal(err)
	}
	got := installed(t, dir)
	if got[0] != "engine" || got[1] != "mouse" || got[2] != "# Secret code remake\nv1" {
		t.Fatalf("got %q", got)
	}
	if read(t, dir, backupName) != original {
		t.Fatal("backup is not the original")
	}
}

func TestInstallingAgainUpdatesTheModAndKeepsTheOriginalBackup(t *testing.T) {
	dir, v := makeGame(t, "engine", "placeholder", "")
	original := read(t, dir, archiveName)
	install(dir, testMod, v)
	newer := map[int][]byte{1: []byte("mouse"), 2: []byte("# Secret code remake\nv2")}
	if err := install(dir, newer, v); err != nil {
		t.Fatal(err)
	}
	if installed(t, dir)[2] != "# Secret code remake\nv2" || read(t, dir, backupName) != original {
		t.Fatal("not updated from the original")
	}
}

func TestInstallRefusesAnythingItDoesNotKnow(t *testing.T) {
	for name, codes := range map[string][]string{
		"another game version":  {"engine 2", "placeholder", ""},
		"another mod in a slot": {"engine", "placeholder", "someone else's"},
	} {
		dir, v := makeGame(t, codes...)
		before := read(t, dir, archiveName)
		if install(dir, testMod, v) == nil {
			t.Errorf("%s: installed", name)
		}
		if read(t, dir, archiveName) != before {
			t.Errorf("%s: changed the game", name)
		}
		if _, err := os.Stat(filepath.Join(dir, backupName)); err == nil {
			t.Errorf("%s: left a backup", name)
		}
	}
}

func TestUpdatingNeedsTheBackup(t *testing.T) {
	dir, v := makeGame(t, "engine", "placeholder", "")
	install(dir, testMod, v)
	os.Remove(filepath.Join(dir, backupName))
	if install(dir, testMod, v) == nil || uninstall(dir, v) == nil {
		t.Fatal("expected errors")
	}
}

func TestUninstallRestoresTheOriginal(t *testing.T) {
	dir, v := makeGame(t, "engine", "placeholder", "")
	original := read(t, dir, archiveName)
	install(dir, testMod, v)
	if err := uninstall(dir, v); err != nil {
		t.Fatal(err)
	}
	if read(t, dir, archiveName) != original {
		t.Fatal("not restored")
	}
	if _, err := os.Stat(filepath.Join(dir, backupName)); err == nil {
		t.Fatal("backup left behind")
	}
}

func TestUninstallNeverOverwritesAGameUpdate(t *testing.T) {
	dir, v := makeGame(t, "engine", "placeholder", "")
	install(dir, testMod, v)
	writeGame(t, dir, "engine 2", "placeholder", "") // Steam updated the game
	updated := read(t, dir, archiveName)
	if uninstall(dir, v) == nil || read(t, dir, archiveName) != updated {
		t.Fatal("overwrote the update")
	}
}

func TestAFolderWithoutTheGame(t *testing.T) {
	if install(t.TempDir(), testMod, version{}) == nil {
		t.Fatal("expected an error")
	}
}
