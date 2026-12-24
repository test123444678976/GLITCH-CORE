#!/bin/sh
# GLITCH//CORE Raspberry Pi 4B: start LXQt from a local console with startx.
# No display manager is required for this first graphical milestone.
exec dbus-run-session -- startlxqt
