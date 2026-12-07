# luarmor-loader

Clean rebuild of the Luarmor v4 loader stub. Same job as the 1298 byte original, readable, validated, and it does not cache garbage.

## Use

    loadstring(game:HttpGet("https://raw.githubusercontent.com/bensagat2-bot/luarmor-loader/main/LuarmorLoader.lua"))()

Or paste `LuarmorLoader.lua` straight into the executor. Or from disk:

    loadstring(readfile("LuarmorLoader.lua"))()

## What it does

1. Looks for the bootstrapper in `static_content_170926/init-81d0bef710f-novend.lua`
2. Validates it (length + `superflow_bytecode` marker), compiles it, runs it with the script id
3. On a miss: downloads `https://cdn.luarmor.net/v4_init_novendgood.lua` with `User-Agent: Roblox/WinInet`, validates, caches, runs

## The data block

The bootstrapper is not self-contained. At chunk line 8 it reads @@_bsdata0[9]@@ and @@_bsdata0[6]@@ while building
its handler table. Drop that global and it dies before the GUI with:

    attempt to index nil with number

The loader installs it before every run, into every env the bootstrapper might resolve through
(@@getgenv()@@, @@getfenv()@@, @@_G@@, plus a bare global assignment), so a sandboxed executor cannot starve it.

## Why the validation matters

`cdn.luarmor.net` sniffs the User-Agent. The default agent gets a 328 byte kick stub instead of the 731,000 byte bootstrapper:

    real init: 731000 bytes -> valid: true
    kick stub:    328 bytes -> valid: false

The original stub only checked `#a > 2000` on the cache read and never checked the download at all, so a bad fetch got written to disk and stayed there.

## Public handle

    getgenv().LuarmorLoader.load(scriptId, opts)   -- opts = { forceRefresh, quiet }
    getgenv().LuarmorLoader.refresh()              -- force a refetch
    getgenv().LuarmorLoader.fetch(url)             -- raw download, executor-agnostic
    getgenv().LuarmorLoader.valid(src)             -- validator on its own
    getgenv().LuarmorLoader.Config                 -- script id, cache dir, endpoint, UA

## Config

    ScriptId  = "81d0bef710f-novend"
    CacheDir  = "static_content_170926"
    InitUrl   = "https://cdn.luarmor.net/v4_init_novendgood.lua"
    UserAgent = "Roblox/WinInet"
    MinBytes  = 2000
    Marker    = "superflow_bytecode"

Swap `ScriptId` for another Luarmor script and the cache path, cache key and the argument handed to the bootstrapper all follow. `CacheDir` is shared by every Luarmor v4 script on purpose.

## Tests

    luau selftest.luau

19 assertions: cold start, warm start, corrupt cache, kick stub rejection, forceRefresh, offline. All green.

## Read this before using anything here

**The rebuilt loaders cannot be the entry point.** The bootstrapper hashes the loader source and
refuses anything that is not Luarmor's own bytes:

- hardened build -> @@Loader Failed / State294@@ (check could not run: @@pcall@@ + extra frame)
- faithful build -> @@Auth Error: This loader code is outdated@@ (source hash mismatch)

That is the whole point of the check. What works is Luarmor's own loader URL:

    loadstring(game:HttpGet("https://api.luarmor.net/files/v4/loaders/ff2f66df8811e8d694770d532d0a0d1f.lua"))()

If you hit a poisoned cache, run @@LuarmorCacheGuard.lua@@ instead: it validates and clears the cache
entry, then hands off to the genuine loader.

## Two builds

| file | when to use it |
|---|---|
| @@LuarmorLoader.lua@@ | hardened: validated cache, stub rejection, executor-agnostic fetch, public handle |
| @@LuarmorLoaderFaithful.lua@@ | byte-faithful: original semantics, names instead of letters, nothing added |

The bootstrapper inspects its caller and runs its own integrity checks. If the hardened build
reports **Loader Failed / State294**, the wrapper is what it is objecting to - the @@pcall@@ around
the bootstrapper call and the extra frame from @@run()@@. Use the faithful build: it returns from the
top level of the chunk exactly like the original 1298 byte stub, with @@_bsdata0@@ set as a bare global
and @@ldrupd8m@@ assigned in the fetch branch.

## Scope

Client half only. The bootstrapper still does the key + HWID handshake and pulls the encrypted script from Luarmor. This repo makes that half correct, cached and debuggable.
