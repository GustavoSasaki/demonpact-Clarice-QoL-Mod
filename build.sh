#!/bin/sh
# Test, then build the Windows and Linux programs into dist/.
set -e
cd "$(dirname "$0")"
go test ./...
for target in windows/amd64 linux/amd64; do
	os=${target%/*}
	suffix=
	[ "$os" = windows ] && suffix=.exe
	CGO_ENABLED=0 GOOS=$os GOARCH=${target#*/} \
		go build -trimpath -ldflags="-s -w" -o "dist/demonpact-mod-$os$suffix" .
done
ls -l dist
