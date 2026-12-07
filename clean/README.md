# clean/

Readable source. No obfuscation, no VM, no bytecode.

| file | what |
|---|---|
| `LuarmorV4.lua` | the whole pipeline in one file, ~380 lines |
| `chacha20.lua` | the cipher on its own, Lua 5.4, verified |
| `chacha_test.lua` | RFC 8439 section 2.3.2 vector, run it |
| `smoke.luau` | boots `LuarmorV4.lua` under Luau CLI with stubs |

## Verified

    lua chacha_test.lua
    RFC 8439 vector: PASS
    keystream: 10f1e7e4d13b5915500fdd1fa32071c4c7d1f4c733c068030422aa9ac3d46c4e

    luau smoke.luau
    module loaded: table
    valid(bootstrapper shape): true
    valid(kick stub): false
    chacha RFC 8439: PASS
    load ok: true   source: network
    cache written: true
    _bsdata0 installed: true

## What `LuarmorV4.lua` contains, in order

    Config              script id, cache dir, endpoint, UA, validation floor
    environment         executor-agnostic request / loadstring resolution
    transport           fetch with User-Agent: Roblox/WinInet
    cache               path, read, write, mkdir
    validation          length + superflow_bytecode marker
    data block          _bsdata0, installed into every env target
    cipher              ChaCha20, quarter round lifted from handler [3]
    gui                 Folder -> ScreenGui -> Frame -> Path2D, progress line
    auth                FILL - endpoint is not in any client artifact
    run                 warm path, cold path, both with data installed

## The one hole

`V4.authorize` returns `nil, "endpoint not recoverable from the client"`. The license call and the
ChaCha key schedule are server side and encrypted inside the VM. Everything on either side of that
call is implemented and runs.

## Why this cannot be the loader

Luarmor hashes the loader source. Rebuilt source -> `Auth Error: This loader code is outdated`.
Wrapped in pcall -> `State294`. Only Luarmor's own bytes pass. This file is for reading and for
building tools around the loader, not for replacing it.
