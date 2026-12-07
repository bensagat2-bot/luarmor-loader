# Luarmor V4 - protection stack, core functions, and what is actually stealable

## 1. Layer map

| # | artifact | size | job |
|---|---|---|---|
| 1 | loader stub | 1298 B | cache lookup, fetch, set `_bsdata0` global, call the bootstrapper |
| 2 | CDN gate | - | `cdn.luarmor.net` serves a 328 B kick stub unless `User-Agent: Roblox/WinInet` |
| 3 | bootstrapper | 731,000 B | a Luau VM: 169 handlers, zero plaintext, zero `loadstring` |
| 4 | identity check | - | hashes the loader source; `State294` if it cannot, `"outdated"` if it does not match |
| 5 | payload cipher | - | ChaCha20, keyed from `_bsdata0` plus the server response |
| 6 | execution | - | happens outside the bootstrapper, in the executor's env |

## 2. The primitive table - the "core functions"

117 slots, indexed by the VM as `z[n]`. The real ones:

| slot | builtin | slot | builtin |
|---|---|---|---|
| 15 | string.pack | 57 | bit32.band |
| 16 | buffer.readstring | 60 | buffer.readi16 |
| 22 | bit32.rrotate | 63 | coroutine.yield |
| 23 | xpcall | 64 | buffer.len |
| 24 | select | 67 | string.unpack |
| 25 | buffer.writebits | 68 | bit32.lshift |
| 28 | string.gsub | 69 | buffer.readbits |
| 29 | string.byte | 70 | buffer.writei8 |
| 30 | ipairs | 71 | buffer.tostring |
| 31 | buffer.create | 72 | tostring |
| 33 | table.concat | 75 | string.sub |
| 34 | pcall | 76 | table.clear |
| 35 | bit32.bor | 77 | bit32.bxor |
| 36 | coroutine.isyieldable | 79 | unpack |
| 37 | bit32.countrz | 81 | setmetatable |
| 38 | bit32.bnot | 83 | bit32.rshift |
| 39 | setfenv | 89 | string.format |
| 42 | buffer.writeu16 | 90 | coroutine.status |
| 46 | string.rep | 91 | buffer.writef32 |
| 47 | buffer.writestring | 93 | rawget |
| 51 | coroutine.create | 94 | bit32.countlz |
| 53 | buffer.fromstring | 96 | coroutine.running |
| 54 | string.char | 97 | table.insert |
| 55 | buffer.writei16 | 98 | string.gmatch |
| 56 | rawset | 99 | table.create |
| 58 | getmetatable | 100 | string.match |
| 59 | coroutine.close | 102 | table.move |
| 104 | getfenv | 107 | buffer.readu16 |
| 108 | buffer.writeu32 | 109 | buffer.writeu8 |
| 112 | buffer.readf64 | 113 | next |
| 115 | string.find | 116 | buffer.readi32 |
| 118 | coroutine.resume | 122 | buffer.readi8 |
| 123 | pairs | 124 | tonumber |
| 125 | bit32.lrotate | 126 | buffer.writef64 |
| 14 | buffer.readu32 | 17 | string.byte |

**There is no `loadstring` and no `load` in this table.** That is the single most important fact in
this document - see section 6.

## 3. The handler table - the program

`cE` is the entry, `fD` seeds it:

    fD = function(z) return true, 34, nil, nil, ... end

`cE` runs `while a do ... end`, dispatching `z:FD(...)`, `z:XD(...)`, `z:cD(...)` and so on.
169 named handlers plus the numeric slots. Each returns `(nextState, reg1, reg2, ...)`.
The program is the graph, not a byte stream.

## 4. The payload cipher - ChaCha20

Handler `[3]` is the quarter-round. Renamed:

    [3] = function(z)
      return function(state)
        local s = state[1]                 -- 16 word state
        return function(a, blocks)
          local k = a[13]
          for k = 1, blocks, 2 do          -- 10 double rounds = ChaCha20
            for l = 1, 32, 4 do
              local a0, a1 = s:JE(m, l-1), l
              local a2, a3 = s:JE(m, a1), l+1
              local a4, a5 = s:JE(m, a2), l+2
              local a6, a7 = s:JE(m, a3), l+3
              local x, w, y, v = a[a0], a[a4], a[a2], a[a6]
              w = (w + y) % 4294967296                 -- a += b
              r = bxor(x, w)
              x = bor(lshift(r, 16), rshift(r, 16))    -- rotl 16
              v = (v + x) % 4294967296                 -- c += d
              r = bxor(y, v)
              y = bor(lshift(r, 12), rshift(r, 20))    -- rotl 12
              w = band((w + y), 4294967295)            -- a += b
              r = bxor(x, w)
              x = bor(lshift(r, 8), rshift(r, 24))     -- rotl 8
              v = (v + x) % 4294967296
              r = bxor(y, v)
              y = bor(lshift(r, 7), rshift(r, 25))     -- rotl 7
              a[a0], a[a4], a[a2], a[a6] = w, x, y, v
            end
          end
        end
      end
    end

Rotations 16/12/8/7, 20 rounds, 32-bit add with `% 4294967296` wrap, `bit32.bxor` for the XOR.
That is ChaCha20 and nothing else. The sigma constant is not a literal - it is assembled from the
per-script blob at runtime, which is why a plain constant search finds nothing.

## 5. Obfuscation masks

The bytecode blobs are XORed with broadcast-byte masks. Present in the source as decimal literals:

| literal | hex | byte |
|---|---|---|
| 454761243 | 0x1B1B1B1B | 0x1B |
| 1819044972 | 0x6C6C6C6C | 0x6C |
| 555819297 | 0x21212121 | 0x21 |
| 1347440720 | 0x50505050 | 0x50 |
| 774778414 | 0x2E2E2E2E | 0x2E |
| 1162167621 | 0x45454545 | 0x45 |
| 3722304989 | 0xDDDDDDDD | 0xDD |
| 4076008178 | 0xF2F2F2F2 | 0xF2 |
| 4092851187 | 0xF3F3F3F3 | 0xF3 |

## 6. The gap that matters

The bootstrapper cannot compile Lua. No `loadstring`, no `load`, no `string.dump` in the primitive
table. It decrypts bytes and it hands something back - in a stubbed environment, stage 1 returns a
function and calling it builds the GUI.

Which means: **the plaintext script has to be compiled by the executor, outside the VM.** Every layer
above is protecting the moment before that call, not the call itself.

## 7. What is actually stealable, and where

Nothing past the GUI without a valid key - the server will not hand over ciphertext for a script id
without one, and the ChaCha key is derived per license.

With a key, the plaintext exists in exactly three places, in order of ease:

1. **`loadstring` in the executor env.** Hook it. Anything Luarmor compiles passes through the
   argument list in the clear. This is the standard dump and it does not care about the VM.
2. **The decryption boundary.** `buffer.tostring` (slot 71) and `string.char` (slot 54) both turn the
   keystream output into a string. Wrap them and log every result longer than a few hundred bytes.
3. **The compiled function.** `getscriptbytecode` on the chunk, or `debug.info(f, "s")` if the
   executor exposes source. Bypasses the cipher entirely.

`deobf/harness.luau` already does (1) - it replaces `loadstring` in the env proxy and dumps anything
the VM compiles between `[[CAPTURE_BEGIN]]` markers. That hook is the whole answer to "how do they steal it".

## 8. Why the rebuild could not run

The identity check hashes the loader source. Rebuilt loader -> different bytes -> `Auth Error: This
loader code is outdated`. Hardened loader with a `pcall` wrapper -> check cannot resolve its caller ->
`State294`. Both are the same check, failing two different ways. Only Luarmor's own loader passes.
