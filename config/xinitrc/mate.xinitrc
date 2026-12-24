#!/bin/sh
# GLITCH//CORE x86_64: start MATE from a local console with startx.
# LightDM is intentionally deferred until the manual session is proven.
exec dbus-run-session -- mate-session
