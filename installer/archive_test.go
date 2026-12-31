package installer

import (
	"bytes"
	"compress/zlib"
	"testing"
)

// fakeScripts writes a Scripts.rvdata2 the way the game does: a Marshal array
// of [id, name, zlib(code)], with encoding flags on the strings.
func fakeScripts(codes ...string) []byte {
	var b bytes.Buffer
	b.Write([]byte{4, 8, '['})
	b.Write(marshalInt(len(codes)))
	for i, code := range codes {
		b.Write([]byte{'[', 8, 'i'})
		b.Write(marshalInt(i + 1))
		b.Write([]byte{'I', '"'})
		b.Write(marshalInt(1))
		b.WriteByte('n')
		if i == 0 {
			b.Write([]byte{6, ':', 6, 'E', 'T'})
		} else {
			b.Write([]byte{6, ';', 0, 'T'})
		}
		var packed bytes.Buffer
		w := zlib.NewWriter(&packed)
		w.Write([]byte(code))
		w.Close()
		b.WriteByte('"')
		b.Write(marshalInt(packed.Len()))
		b.Write(packed.Bytes())
	}
	return b.Bytes()
}

func codesOf(t *testing.T, data []byte) []string {
	t.Helper()
	scripts, err := parseScripts(data)
	if err != nil {
		t.Fatal(err)
	}
	var codes []string
	for _, s := range scripts {
		codes = append(codes, string(s.code))
	}
	return codes
}

func TestArchiveSurvivesARoundTrip(t *testing.T) {
	in := &archive{seed: 7, entries: []entry{
		{name: []byte(`Data\Scripts.rvdata2`), key: 0x1234, data: []byte("scripts")},
		{name: []byte(`Graphics\a.png`), key: 0xdeadbeef, data: []byte("a picture, 17 b.")},
	}}
	raw := in.bytes()
	out, err := parseArchive(raw)
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(out.bytes(), raw) || string(out.entries[1].data) != "a picture, 17 b." {
		t.Fatal("archive changed")
	}
}

func TestBadArchivesAreRejected(t *testing.T) {
	good := (&archive{seed: 1, entries: []entry{{name: []byte("x"), data: []byte("1234")}}}).bytes()
	for _, raw := range [][]byte{nil, []byte("not an archive at all"), good[:len(good)-2], good[:20]} {
		if _, err := parseArchive(raw); err == nil {
			t.Errorf("accepted %d bytes", len(raw))
		}
	}
}

func TestReplacingSlotsLeavesTheOthersAlone(t *testing.T) {
	long := string(bytes.Repeat([]byte("abcdefghij"), 500))
	data := fakeScripts("one", "", "three")
	out, err := replaceScripts(data, map[int][]byte{1: []byte("new " + long)})
	if err != nil {
		t.Fatal(err)
	}
	got := codesOf(t, out)
	if got[0] != "one" || got[1] != "new "+long || got[2] != "three" {
		t.Fatalf("got %q", got)
	}
}

func TestReplacingAMissingSlotFails(t *testing.T) {
	if _, err := replaceScripts(fakeScripts("one"), map[int][]byte{5: nil}); err == nil {
		t.Fatal("expected an error")
	}
}

// The real game leaves odd bytes after the table's end marker.
func TestBytesAfterTheEndMarkerAreKept(t *testing.T) {
	raw := (&archive{seed: 5, entries: []entry{{name: []byte("x"), data: []byte("1234")}}}).bytes()
	end := 12 + 16 + 1
	copy(raw[end+4:], "leftover-12b")
	out, err := parseArchive(raw)
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(out.bytes(), raw) {
		t.Fatal("changed")
	}
}
