--[[
    ChaCha20 - lifted from the Luarmor V4 bootstrapper (handler [3])

    The VM's quarter round, decompiled to the reference form:

        w = (w + y) % 2^32
        r = bxor(x, w)
        x = rotl(r, 16)
        v = (v + x) % 2^32
        r = bxor(y, v)
        y = rotl(r, 12)
        w = (w + y) % 2^32
        r = bxor(x, w)
        x = rotl(r, 8)
        v = (v + x) % 2^32
        r = bxor(y, v)
        y = rotl(r, 7)

    The VM writes those rotates as bor(lshift(r, n), rshift(r, 32-n)) with n in
    16/12/8/7, wraps every add with % 4294967296, and runs 10 double rounds.

    bit32 does not exist outside Luau, so this file carries its own 32-bit ops.
]]

local band, bor, bxor, bnot = bit32.band, bit32.bor, bit32.bxor, bit32.bnot

local function rotl(x, n)
    return bor(band(x, 0xFFFFFFFF) << n, band(x, 0xFFFFFFFF) >> (32 - n)) & 0xFFFFFFFF
end

local function quarter(a, b, c, d)
    a = (a + b) & 0xFFFFFFFF; d = bxor(d, a); d = rotl(d, 16)
    c = (c + d) & 0xFFFFFFFF; b = bxor(b, c); b = rotl(b, 12)
    a = (a + b) & 0xFFFFFFFF; d = bxor(d, a); d = rotl(d, 8)
    c = (c + d) & 0xFFFFFFFF; b = bxor(b, c); b = rotl(b, 7)
    return a, b, c, d
end

local SIGMA = { 0x61707865, 0x3320646E, 0x79622D32, 0x6B206574 }

-- Accepts 32 key bytes or 8 words, and 12 nonce bytes or 3 words.
local function to_words(v, count)
    if #v == count then return v end
    local w = {}
    for i = 1, count do
        local b = (i - 1) * 4
        w[i] = (v[b + 1] | (v[b + 2] << 8) | (v[b + 3] << 16) | (v[b + 4] << 24)) & 0xFFFFFFFF
    end
    return w
end

local function block(key, counter, nonce)
    local k = to_words(key, 8)
    local n = to_words(nonce, 3)
    local s = {
        SIGMA[1], SIGMA[2], SIGMA[3], SIGMA[4],
        k[1], k[2], k[3], k[4],
        k[5], k[6], k[7], k[8],
        counter & 0xFFFFFFFF,
        n[1], n[2], n[3],
    }
    local w = { table.unpack(s) }

    for _ = 1, 10 do
        w[1], w[5], w[9],  w[13] = quarter(w[1],  w[5],  w[9],  w[13])
        w[2], w[6], w[10], w[14] = quarter(w[2],  w[6],  w[10], w[14])
        w[3], w[7], w[11], w[15] = quarter(w[3],  w[7],  w[11], w[15])
        w[4], w[8], w[12], w[16] = quarter(w[4],  w[8],  w[12], w[16])
        w[1], w[6], w[11], w[16] = quarter(w[1],  w[6],  w[11], w[16])
        w[2], w[7], w[12], w[13] = quarter(w[2],  w[7],  w[12], w[13])
        w[3], w[8], w[9],  w[14] = quarter(w[3],  w[8],  w[9],  w[14])
        w[4], w[5], w[10], w[15] = quarter(w[4],  w[5],  w[10], w[15])
    end

    local out = {}
    for i = 1, 16 do
        out[i] = (w[i] + s[i]) & 0xFFFFFFFF
    end
    return out
end

local function keystream(key, counter, nonce, length)
    local out = {}
    local n = 0
    while n < length do
        local b = block(key, counter, nonce)
        counter = counter + 1
        for i = 1, 16 do
            local word = b[i]
            for shift = 0, 24, 8 do
                n = n + 1
                if n > length then break end
                out[n] = (word >> shift) & 0xFF
            end
        end
    end
    return out
end

local function xor_bytes(data, ks)
    local out = {}
    for i = 1, #data do
        out[i] = bxor(data[i], ks[i])
    end
    return out
end

return {
    block = block,
    keystream = keystream,
    xor = xor_bytes,
    rotl = rotl,
}
