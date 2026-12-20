F='/Applications/The Unarchiver.app/Contents/Frameworks'; /usr/bin/clang -F"$F" -framework XADMaster -framework Foundation -Wl,-rpath,"$F" extract.m -o /tmp/th_extract && /tmp/th_extract
