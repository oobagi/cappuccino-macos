#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
swiftc -swift-version 5 -parse-as-library Sources/Time.swift Tests/TimeTest.swift -o .build/time-test
.build/time-test
swiftc -swift-version 5 -parse-as-library Sources/Shell/*.swift Sources/Mark.swift Tests/UpdateTest.swift -o .build/update-test
.build/update-test
