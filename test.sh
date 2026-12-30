#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p .build
xcrun swiftc -module-cache-path "$PWD/.build/cache" Sources/{Conversion,Word,Mac,FieldAccess,Engine,Guard,Hotkey}.swift Tests/main.swift -o .build/tests
.build/tests "$@"
