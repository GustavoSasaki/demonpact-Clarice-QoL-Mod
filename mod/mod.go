// Package mod holds the scripts that are put into the game.
package mod

import _ "embed"

var (
	//go:embed 121_languages.rb
	translations []byte
	//go:embed 128_mouse.rb
	mouse []byte
	//go:embed 129_codes_and_extras.rb
	codes []byte
	//go:embed 130_walk.rb
	walk []byte
)

// Scripts returns each script by the slot it fills.
func Scripts() map[int][]byte {
	return map[int][]byte{121: translations, 128: mouse, 129: codes, 130: walk}
}
