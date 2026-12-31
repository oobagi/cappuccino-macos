#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
swiftc -swift-version 5 -parse-as-library Sources/Time.swift Sources/Command.swift Tests/TimeTest.swift -o .build/time-test
.build/time-test
swiftc -swift-version 5 -parse-as-library Sources/Time.swift Sources/Command.swift CLI/Picture.swift Tests/PictureTest.swift -o .build/picture-test
.build/picture-test
swiftc -swift-version 5 -parse-as-library Sources/Shell/*.swift Sources/Mark.swift Tests/UpdateTest.swift -o .build/update-test
.build/update-test
swiftc -swift-version 5 -parse-as-library Helper/LidGuard.swift Tests/LidTest.swift -o .build/lid-test
.build/lid-test
swiftc -swift-version 5 -parse-as-library Sources/CommandSetup.swift Tests/CommandSetupTest.swift -o .build/command-setup-test
.build/command-setup-test
