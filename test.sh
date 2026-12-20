#!/bin/bash
set -eu
/usr/bin/clang++ -std=c++17 -O3 test.cpp -framework AudioToolbox -framework CoreFoundation -arch arm64 -arch x86_64 -o /tmp/thtest
python3 fixture.py
python3 verify.py
