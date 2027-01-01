// Installs the Demonpact: Clarice mod into a player's own copy of the game.
package main

import (
	"demonpact-mod-patcher/Languages"
	"demonpact-mod-patcher/installer"
	"demonpact-mod-patcher/mod"
)

func main() {
	installer.Main(mod.Scripts(), languages.Packs)
}
