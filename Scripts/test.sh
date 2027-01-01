#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$PWD/work/cache}"
swiftc Audio/*.swift Tests/VoiceTests.swift -o work/voice-tests
work/voice-tests
swiftc -D PROVIDER_TESTS Intelligence/*.swift Tests/ProviderTests.swift -o work/provider-tests
work/provider-tests
swiftc ComputerUse/*.swift Tests/EngineTests.swift -o work/engine-tests
work/engine-tests
swiftc -target arm64-apple-macosx15.0 App/Session.swift DesignSystem/*.swift Audio/*.swift ComputerUse/*.swift Intelligence/*.swift Tests/SessionTests.swift -o work/session-tests
work/session-tests
swiftc Intelligence/*.swift Tests/ChatGPTTests.swift -o work/chatgpt-tests
work/chatgpt-tests
