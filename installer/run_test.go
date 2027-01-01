package installer

import (
	"strings"
	"testing"

	"demonpact-mod-patcher/mod"
)

func runWith(args []string, typed, here string, v version) (string, int) {
	var out strings.Builder
	code := run(args, strings.NewReader(typed), &out, []string{here}, testMod, testPacks, v)
	return out.String(), code
}

func TestInstallFromTheCommandLine(t *testing.T) {
	dir, v := makeGame(t, "engine", "placeholder", "")
	out, code := runWith([]string{"install", "--game", dir}, "", t.TempDir(), v)
	if code != 0 || installed(t, dir)[1] != "mouse" {
		t.Fatal(out)
	}
}

func TestDoubleClickShowsAMenuAndWaitsBeforeClosing(t *testing.T) {
	dir, v := makeGame(t, "engine", "placeholder", "")
	out, code := runWith(nil, "1\n\n", dir, v)
	if code != 0 || installed(t, dir)[1] != "mouse" || !strings.Contains(out, "Press Enter") {
		t.Fatal(out)
	}
	out, _ = runWith(nil, "2\n\n", dir, v)
	if installed(t, dir)[1] != "placeholder" {
		t.Fatal(out)
	}
}

func TestFailuresAreExplained(t *testing.T) {
	out, code := runWith([]string{"install"}, "", t.TempDir(), version{})
	if code == 0 || !strings.Contains(out, "game folder") {
		t.Fatal(out)
	}
}

func TestTheShippedModIsComplete(t *testing.T) {
	scripts := mod.Scripts()
	if len(scripts) != len(knownVersion.slots) {
		t.Fatal("wrong number of scripts")
	}
	for _, slot := range knownVersion.slots {
		if len(scripts[slot]) == 0 {
			t.Errorf("slot %d is empty", slot)
		}
	}
	if !strings.Contains(string(scripts[129]), modMarker) {
		t.Fatal("the marker that identifies an installed mod is gone")
	}
}
