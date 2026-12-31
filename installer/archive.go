package installer

import (
	"bytes"
	"encoding/binary"
	"errors"
)

// The game's Game.rgss3a: a table of encrypted file entries, then their data.
type archive struct {
	seed    uint32
	entries []entry
	tail    []byte // the unused 12 bytes of the table's end marker
}

type entry struct {
	name []byte
	key  uint32
	data []byte
}

var magic = []byte("RGSSAD\x00\x03")

var errArchive = errors.New("the file is not a readable RPG Maker VX Ace archive")

// crypt is its own inverse.
func crypt(data []byte, key uint32) []byte {
	out := make([]byte, len(data))
	for i := range data {
		out[i] = data[i] ^ byte(key>>(8*(i%4)))
		if i%4 == 3 {
			key = key*7 + 3
		}
	}
	return out
}

func xorName(name []byte, key uint32) []byte {
	out := make([]byte, len(name))
	for i := range name {
		out[i] = name[i] ^ byte(key>>(8*(i%4)))
	}
	return out
}

func parseArchive(raw []byte) (*archive, error) {
	if len(raw) < 12 || !bytes.Equal(raw[:8], magic) {
		return nil, errArchive
	}
	a := &archive{seed: binary.LittleEndian.Uint32(raw[8:])}
	key := a.seed*9 + 3
	size := uint64(len(raw))
	pos := uint64(12)
	word := func(at uint64) uint32 { return binary.LittleEndian.Uint32(raw[at:]) ^ key }
	for {
		if pos+4 > size {
			return nil, errArchive
		}
		offset := uint64(word(pos))
		if offset == 0 {
			if pos+16 > size {
				return nil, errArchive
			}
			a.tail = raw[pos+4 : pos+16]
			return a, nil
		}
		if pos+16 > size {
			return nil, errArchive
		}
		length, fileKey, nameLength := uint64(word(pos+4)), word(pos+8), uint64(word(pos+12))
		pos += 16
		if pos+nameLength > size || offset+length > size {
			return nil, errArchive
		}
		a.entries = append(a.entries, entry{
			name: xorName(raw[pos:pos+nameLength], key),
			key:  fileKey,
			data: crypt(raw[offset:offset+length], fileKey),
		})
		pos += nameLength
	}
}

func (a *archive) bytes() []byte {
	key := a.seed*9 + 3
	offset := 12 + 16
	for _, e := range a.entries {
		offset += 16 + len(e.name)
	}
	out := append([]byte{}, magic...)
	out = binary.LittleEndian.AppendUint32(out, a.seed)
	var body []byte
	for _, e := range a.entries {
		for _, v := range []uint32{uint32(offset), uint32(len(e.data)), e.key, uint32(len(e.name))} {
			out = binary.LittleEndian.AppendUint32(out, v^key)
		}
		out = append(out, xorName(e.name, key)...)
		body = append(body, crypt(e.data, e.key)...)
		offset += len(e.data)
	}
	tail := a.tail
	if tail == nil {
		for range 3 {
			tail = binary.LittleEndian.AppendUint32(tail, key)
		}
	}
	out = binary.LittleEndian.AppendUint32(out, key) // offset 0
	out = append(out, tail...)
	return append(out, body...)
}
