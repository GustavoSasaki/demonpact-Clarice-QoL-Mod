package installer

import (
	"bytes"
	"compress/zlib"
	"errors"
	"fmt"
	"io"
)

// One slot of Scripts.rvdata2. start and end bound its packed code, length
// prefix included, so it can be swapped without rewriting anything else.
type script struct {
	name, code []byte
	start, end int
}

var errScripts = errors.New("the game's script file has an unexpected layout")

// reader walks the part of Ruby's Marshal format that the script file uses.
type reader struct {
	data []byte
	pos  int
}

func (r *reader) next(n int) []byte {
	if n < 0 || r.pos+n > len(r.data) {
		panic(errScripts)
	}
	r.pos += n
	return r.data[r.pos-n : r.pos]
}

func (r *reader) byte() byte { return r.next(1)[0] }

func (r *reader) number() int {
	c := int(int8(r.byte()))
	switch {
	case c == 0:
		return 0
	case c > 4:
		return c - 5
	case c < -4:
		return c + 5
	case c < 0:
		panic(errScripts)
	}
	value := 0
	for i, b := range r.next(c) {
		value |= int(b) << (8 * i)
	}
	return value
}

func (r *reader) str() []byte { return r.next(r.number()) }

func (r *reader) expect(c byte) {
	if r.byte() != c {
		panic(errScripts)
	}
}

// skip passes over a string's encoding flags.
func (r *reader) skip() {
	switch r.byte() {
	case ':', '"':
		r.str()
	case ';', 'i':
		r.number()
	case 'T', 'F', '0':
	default:
		panic(errScripts)
	}
}

// wrapped reads a string that may carry encoding flags, returning its span.
func (r *reader) wrapped() (value []byte, start, end int) {
	kind := r.byte()
	flagged := kind == 'I'
	if flagged {
		kind = r.byte()
	}
	if kind != '"' {
		panic(errScripts)
	}
	start = r.pos
	value = r.str()
	end = r.pos
	if flagged {
		for range r.number() {
			r.skip()
			r.skip()
		}
	}
	return
}

func parseScripts(data []byte) (scripts []script, err error) {
	defer func() {
		if recover() != nil {
			scripts, err = nil, errScripts
		}
	}()
	r := &reader{data: data, pos: 2}
	r.expect('[')
	for range r.number() {
		r.expect('[')
		if r.number() != 3 {
			panic(errScripts)
		}
		r.expect('i')
		r.number()
		name, _, _ := r.wrapped()
		packed, start, end := r.wrapped()
		z, err := zlib.NewReader(bytes.NewReader(packed))
		if err != nil {
			panic(err)
		}
		code, err := io.ReadAll(z)
		if err != nil {
			panic(err)
		}
		scripts = append(scripts, script{name: name, code: code, start: start, end: end})
	}
	return scripts, nil
}

func marshalInt(n int) []byte {
	if n == 0 {
		return []byte{0}
	}
	if n < 123 {
		return []byte{byte(n + 5)}
	}
	out := []byte{0}
	for ; n > 0; n >>= 8 {
		out = append(out, byte(n))
	}
	out[0] = byte(len(out) - 1)
	return out
}

// replaceScripts swaps the code in the given slots.
func replaceScripts(data []byte, code map[int][]byte) ([]byte, error) {
	scripts, err := parseScripts(data)
	if err != nil {
		return nil, err
	}
	for slot := range code {
		if slot < 0 || slot >= len(scripts) {
			return nil, fmt.Errorf("the game has no script slot %d", slot)
		}
	}
	var out []byte
	last := 0
	for i, s := range scripts {
		replacement, ok := code[i]
		if !ok {
			continue
		}
		var packed bytes.Buffer
		w := zlib.NewWriter(&packed)
		w.Write(replacement)
		w.Close()
		out = append(out, data[last:s.start]...)
		out = append(out, marshalInt(packed.Len())...)
		out = append(out, packed.Bytes()...)
		last = s.end
	}
	return append(out, data[last:]...), nil
}
