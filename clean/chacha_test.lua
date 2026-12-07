local M = 0xFFFFFFFF
bit32 = {
  band = function(a,b) return (a&b)&M end,
  bor  = function(a,b) return (a|b)&M end,
  bxor = function(a,b) return (a~b)&M end,
  bnot = function(a) return (~a)&M end,
}
local cc = dofile("chacha20.lua")

-- RFC 8439 section 2.3.2: key = 00..1f, nonce = 000000090000004a00000000, counter = 1
local key = {}
for i = 0, 31 do key[i + 1] = i end
local nonce = { 0x00, 0x00, 0x00, 0x09, 0x00, 0x00, 0x00, 0x4A, 0x00, 0x00, 0x00, 0x00 }

local block = cc.block(key, 1, nonce)
local got = {}
for i = 1, 16 do got[i] = string.format("%08x", block[i]) end
local want = {
  "e4e7f110","15593bd1","1fdd0f50","c47120a3",
  "c7f4d1c7","0368c033","9aaa2204","4e6cd4c3",
  "466482d2","09aa9f07","05d7c214","a2028bd9",
  "d19c12b5","b94e16de","e883d0cb","4e3c50a2",
}

local ok = true
for i = 1, 16 do
  if got[i] ~= want[i] then ok = false; print(string.format("word %2d  got %s  want %s", i, got[i], want[i])) end
end
print(ok and "RFC 8439 vector: PASS" or "RFC 8439 vector: FAIL")

-- keystream as bytes, first 32
local ks = cc.keystream(key, 1, nonce, 32)
local hex = {}
for i = 1, 32 do hex[i] = string.format("%02x", ks[i]) end
print("keystream:", table.concat(hex))
print("expect   : 10f1e7e4d13b5915500fdd1fa32071c4c7d1f4c733c068030422aa9ac3d46c4e")
