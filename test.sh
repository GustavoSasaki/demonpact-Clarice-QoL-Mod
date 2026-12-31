#!/bin/sh
# Run the tests. Set DEMONPACT_GAME to an unpacked game to run all of them.
cd "$(dirname "$0")"
if [ -n "$DEMONPACT_GAME" ]; then
	files=$(ls tests/*_test.rb)
else
	files=$(grep -L -E "event_helper|walk_helper" tests/*_test.rb)
	echo "DEMONPACT_GAME is not set: skipping the tests that need the game."
fi
exec ruby -e 'ARGV.each { |f| require File.expand_path(f) }' $files
