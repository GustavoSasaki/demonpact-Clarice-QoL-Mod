// Package languages holds the language packs that ship with the mod.
package languages

import "embed"

//go:embed */*.txt
var Packs embed.FS
