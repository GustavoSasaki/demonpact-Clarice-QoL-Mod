package main

import (
	"bytes"
	"encoding/binary"
	"os"
	"testing"
	"unicode/utf16"
)

// Go links this file into the Windows program, so players see who it is.
func TestTheWindowsProgramDescribesItself(t *testing.T) {
	data, err := os.ReadFile("rsrc_windows_amd64.syso")
	if err != nil {
		t.Fatal(err)
	}
	for _, text := range []string{
		"ProductName", "Demonpact: Clarice QoL mod",
		"FileDescription", "Installer for the Demonpact: Clarice QoL mod",
		"ProductVersion", "1.3.0.0",
	} {
		var wide []byte
		for _, unit := range utf16.Encode([]rune(text)) {
			wide = binary.LittleEndian.AppendUint16(wide, unit)
		}
		if !bytes.Contains(data, wide) {
			t.Errorf("the version details lack %q", text)
		}
	}
}
