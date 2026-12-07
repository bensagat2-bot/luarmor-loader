local E = getfenv()
local function rg(k, v) rawset(E, k, v) end
local G = {}
rg("getgenv", function() return G end)
local FS = {}
rg("readfile", function(p) error("no file", 2) end)
rg("writefile", function(p, d) FS[p] = d end)
rg("isfolder", function() return true end)
rg("makefolder", function() end)
rg("warn", function(...) print("[warn]", ...) end)

local BOOT = "-- superflow_bytecode\n" .. string.rep("-- pad\n", 400) ..
  "local id = ...\nassert(type(_bsdata0) == 'table' and #_bsdata0 == 12)\nreturn { id = id, data = #_bsdata0 }\n"
rg("request", function(o) return { StatusCode = 200, Body = BOOT } end)
rg("game", { HttpGet = function() return BOOT end })

local SRC = [===[
--[[
    Luarmor V4 - readable source
    ============================

    Everything that can be reconstructed from the shipped artifacts, in one file,
    in the order it happens.

    What is observed and exact:
      * the loader flow, cache path, cache id, the _bsdata0 block
      * the CDN gate (User-Agent: Roblox/WinInet)
      * the progress line format, lifted from the bootstrapper's only plaintext
      * the GUI object order: Folder, ScreenGui, Frame, Path2D
      * the payload cipher: ChaCha20, verified against RFC 8439
      * the checks that fire: State294, "loader code is outdated"

    What is not in any artifact on the client:
      * the license endpoint and its request shape
      * the ChaCha key schedule (derived server side, per license)
      * the payload itself

    Those are marked FILL. Everything else runs.
]]

local V4 = {}

--------------------------------------------------------------------- config

V4.Config = {
    ScriptId   = "81d0bef710f-novend",
    CacheDir   = "static_content_170926",
    InitUrl    = "https://cdn.luarmor.net/v4_init_novendgood.lua",
    UserAgent  = "Roblox/WinInet",
    MinBytes   = 2000,
    Marker     = "superflow_bytecode",
}

local C = V4.Config
local G = getgenv and getgenv() or _G

----------------------------------------------------------------- environment

local function pick(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if v ~= nil then return v end
    end
    return nil
end

local compile = loadstring or load
local request = pick(
    G.request, G.http_request,
    G.syn and G.syn.request,
    G.http and G.http.request
)

------------------------------------------------------------------- transport

-- The CDN sniffs the agent. Anything that is not Roblox-shaped gets a 328 byte
-- kick stub instead of the 731,000 byte bootstrapper.
function V4.fetch(url)
    if request then
        local ok, res = pcall(request, {
            Url = url,
            Method = "GET",
            Headers = { ["User-Agent"] = C.UserAgent },
        })
        if ok and type(res) == "table" then
            local body = res.Body or res.body
            local code = res.StatusCode or res.status_code
            if type(body) == "string" and #body > 0 and (code == nil or code == 200) then
                return body
            end
        end
    end

    if game and game.HttpGet then
        local ok, body = pcall(function() return game:HttpGet(url) end)
        if ok and type(body) == "string" and #body > 0 then
            return body
        end
    end

    return nil
end

----------------------------------------------------------------------- cache

function V4.cachePath(scriptId)
    return C.CacheDir .. "/init-" .. (scriptId or C.ScriptId) .. ".lua"
end

function V4.readCache(path)
    if not readfile then return nil end
    local ok, data = pcall(readfile, path)
    if ok and type(data) == "string" then return data end
    return nil
end

function V4.writeCache(path, data)
    if not writefile then return false end
    return (pcall(writefile, path, data))
end

function V4.ensureDir(dir)
    if not makefolder then return end
    if isfolder and isfolder(dir) then return end
    pcall(makefolder, dir)
end

------------------------------------------------------------------ validation

-- The original only checked #src > 2000 on the cache read, and never checked
-- the download at all. That is how a 328 byte stub ends up cached forever.
function V4.valid(src)
    if type(src) ~= "string" then return false end
    if #src <= C.MinBytes then return false end
    if not src:find(C.Marker, 1, true) then return false end
    return true
end

-------------------------------------------------------------------- data block

-- The bootstrapper is not self-contained. At chunk line 8 it builds its handler
-- table and reads _bsdata0[9] and _bsdata0[6] while doing it. Without the global
-- it dies with "attempt to index nil with number" before the GUI exists.
--
-- It has to be a global: the bootstrapper is compiled into the same environment
-- this chunk runs in.
V4.Data = {
    3327256716,
    "96a4fdb0ddb46cba3802823ebd805c2dab1abbde872855cadc7f31e7865de0b7bc5be76a6713caa8c635cf153dbeec738777d0a470b035da44da200f1438ec4f7b05a35aafa3",
    1796607132,
    12871488,
    6622745,
    "\168\79\185\152\17\32\90\49\99\254\131\248\156\79\83\144\84\28\27\79\164\176\49\121\0\64\178\3",
    2071519772,
    2558400,
    "\17\87\200\188\0\55\6\205\15\148\120\103\201\70\247\21\48\210\184\65\233\170\181\214\137\126\247",
    8332700,
    38952810,
    "a89bd64b6ff702b13476a54ac9cf7b3510f14588d2b8c1603ee2c484d0a36c1268f595e68b086b7ed7c31ce9064f5ffb8a5b1317cfaebf5ff42491fba30a569e250fce7c3fea0a92e69c4c237769bf125c097d82f551580894d03ac1ace9d547be174bee0ad3403d64eb1159d48cb41d9b084bd8131f997d870d0fe859bd361161ea7c5903256d3ee131eadbe4a97aa73c7d04d56579585439a0f716d65b04561e1ca00876367bcd360ac1f6cc07e1dcbd710dcc700ffb919fe14a32d2522bf7af56216cae8508d7d3fe7c49567125fe3c02c5ca711b4db7",
}

function V4.installData()
    local function put(t)
        if type(t) == "table" then pcall(rawset, t, "_bsdata0", V4.Data) end
    end
    put(G)
    if getfenv then
        local ok, env = pcall(getfenv)
        if ok then put(env) end
    end
    put(_G)
    pcall(function() _bsdata0 = V4.Data end)
end

------------------------------------------------------------------------ cipher

-- Lifted from handler [3]. Rotations 16/12/8/7, 10 double rounds, 32-bit add
-- with wrap. Verified against the RFC 8439 section 2.3.2 vector.
local M32 = 0xFFFFFFFF
local band, bor, bxor = bit32.band, bit32.bor, bit32.bxor
local lshift, rshift = bit32.lshift, bit32.rshift

local function rotl(x, n)
    return bor(lshift(band(x, M32), n), rshift(band(x, M32), 32 - n))
end

local function quarter(a, b, c, d)
    a = band(a + b, M32); d = rotl(bxor(d, a), 16)
    c = band(c + d, M32); b = rotl(bxor(b, c), 12)
    a = band(a + b, M32); d = rotl(bxor(d, a), 8)
    c = band(c + d, M32); b = rotl(bxor(b, c), 7)
    return a, b, c, d
end

local SIGMA = { 0x61707865, 0x3320646E, 0x79622D32, 0x6B206574 }

local function words(v, count)
    if #v == count then return v end
    local w = {}
    for i = 1, count do
        local b = (i - 1) * 4
        w[i] = band(v[b + 1] + v[b + 2] * 256 + v[b + 3] * 65536 + v[b + 4] * 16777216, M32)
    end
    return w
end

function V4.chachaBlock(key, counter, nonce)
    local k, n = words(key, 8), words(nonce, 3)
    local s = {
        SIGMA[1], SIGMA[2], SIGMA[3], SIGMA[4],
        k[1], k[2], k[3], k[4],
        k[5], k[6], k[7], k[8],
        band(counter, M32),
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
    for i = 1, 16 do out[i] = band(w[i] + s[i], M32) end
    return out
end

function V4.chachaXor(key, nonce, data, counter)
    counter = counter or 1
    local out = {}
    local n = 0
    while n < #data do
        local b = V4.chachaBlock(key, counter, nonce)
        counter = counter + 1
        for i = 1, 16 do
            local word = b[i]
            for shift = 0, 24, 8 do
                n = n + 1
                if n > #data then break end
                out[n] = bxor(data[n], band(rshift(word, shift), 0xFF))
            end
        end
    end
    return out
end

--------------------------------------------------------------------------- gui

-- Object order observed from the running bootstrapper:
--   Folder -> ScreenGui -> Frame -> Path2D
-- The progress line format is the only plaintext string in the whole 731 KB:
--   "[" .. ("#"):rep(n) .. (" "):rep(20 - n) .. "] (" .. pct .. "%) - "
local BAR = 20

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function statusLine(frac, text)
    local n = math.floor(clamp(frac, 0, 1) * BAR)
    return "[" .. ("#"):rep(n) .. (" "):rep(BAR - n) .. "] (" ..
        math.floor(frac * 100) .. "%) - " .. tostring(text or "")
end

function V4.gui(parent)
    if not Instance then return nil end
    local folder = Instance.new("Folder")
    folder.Name = "LuarmorV4"

    local gui = Instance.new("ScreenGui")
    gui.Name = "LuarmorV4"
    gui.ResetOnSpawn = false
    gui.Parent = parent or (gethui and gethui()) or game:GetService("CoreGui")

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 420, 0, 160)
    frame.Position = UDim2.new(0.5, -210, 0.5, -80)
    frame.BackgroundColor3 = Color3.new(0.13, 0.13, 0.13)
    frame.BorderSizePixel = 0
    frame.Parent = gui

    local path = Instance.new("Path2D")
    path.Parent = frame

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -24, 1, -24)
    label.Position = UDim2.new(0, 12, 0, 12)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.new(1, 1, 1)
    label.Text = statusLine(0, "starting")
    label.Parent = frame

    V4.ui = { folder = folder, gui = gui, frame = frame, label = label, path = path }

    function V4.setStatus(frac, text)
        label.Text = statusLine(frac, text)
    end

    return V4.ui
end

-------------------------------------------------------------------------- auth

-- FILL: the license endpoint. It is not in any client artifact - the bootstrapper
-- holds it as VM bytecode, encrypted. Shape is a POST carrying the key, the HWID
-- and the script id, returning the ChaCha key material plus the ciphertext.
-- Everything either side of this call is implemented here.
function V4.authorize(key, hwid)
    return nil, "authorize: endpoint not recoverable from the client"
end

---------------------------------------------------------------------------- run

function V4.load(scriptId, opts)
    scriptId = scriptId or C.ScriptId
    opts = opts or {}
    local path = V4.cachePath(scriptId)

    -- warm path
    if not opts.forceRefresh then
        local cached = V4.readCache(path)
        if V4.valid(cached) then
            V4.installData()
            local chunk = compile(cached)
            if chunk then
                local ok, result = pcall(chunk, scriptId)
                if ok then return result, "cache" end
                warn("luarmor: cached bootstrapper failed: " .. tostring(result))
            end
        end
    end

    -- cold path
    V4.ensureDir(C.CacheDir)
    if V4.ui then V4.setStatus(0.1, "downloading") end

    local url = C.InitUrl .. (G._ca920af6193 or "")
    local body = V4.fetch(url)
    if not body then
        return nil, "download failed: no response from " .. C.InitUrl
    end
    if not V4.valid(body) then
        return nil, "download rejected: server returned a stub (" .. #body .. " bytes)"
    end

    if V4.ui then V4.setStatus(0.5, "caching") end
    V4.writeCache(path, body)
    G.ldrupd8m = body

    V4.installData()
    local chunk, err = compile(body)
    if not chunk then return nil, "compile failed: " .. tostring(err) end

    if V4.ui then V4.setStatus(1, "running") end
    local ok, result = pcall(chunk, scriptId)
    if not ok then return nil, "bootstrapper error: " .. tostring(result) end
    return result, "network"
end

G.LuarmorV4 = V4
return V4

]===]

local V4 = assert(loadstring(SRC, "LuarmorV4"))()
print("module loaded:", type(V4))
print("valid(bootstrapper shape):", V4.valid(string.rep("a", 3000) .. "superflow_bytecode"))
print("valid(kick stub):", V4.valid("-- If you are seeing this, it means your executor is not supported by Luarmor."))

local key = {}
for i = 0, 31 do key[i + 1] = i end
local nonce = { 0x00,0x00,0x00,0x09, 0x00,0x00,0x00,0x4A, 0x00,0x00,0x00,0x00 }
local b = V4.chachaBlock(key, 1, nonce)
local got = {}
for i = 1, 16 do got[i] = string.format("%08x", b[i]) end
local want = "e4e7f110 15593bd1 1fdd0f50 c47120a3 c7f4d1c7 0368c033 9aaa2204 4e6cd4c3 466482d2 09aa9f07 05d7c214 a2028bd9 d19c12b5 b94e16de e883d0cb 4e3c50a2"
print("chacha RFC 8439:", table.concat(got, " ") == want and "PASS" or ("FAIL -> " .. table.concat(got, " ")))

local res, source = V4.load()
print("load ok:", type(res) == "table" and res.id == "81d0bef710f-novend", "source:", source)
print("cache written:", FS["static_content_170926/init-81d0bef710f-novend.lua"] ~= nil)
print("_bsdata0 installed:", rawget(E, "_bsdata0") ~= nil)
