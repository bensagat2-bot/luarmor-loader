-- selftest for the rebuilt Luarmor loader, run under Luau CLI
local E = getfenv()
local function rawset_global(k, v) rawset(E, k, v) end

local G = {}
rawset_global("getgenv", function() return G end)

local FS = {}
local calls = { fetch = 0, write = 0, read = 0, folder = 0 }
local NEXT_BODY = ""

rawset_global("readfile", function(p) calls.read = calls.read + 1 local v = FS[p] if not v then error("no file: " .. tostring(p), 2) end return v end)
rawset_global("writefile", function(p, d) calls.write = calls.write + 1 FS[p] = d end)
rawset_global("isfolder", function(p) return true end)
rawset_global("makefolder", function(p) calls.folder = calls.folder + 1 end)
rawset_global("warn", function(...) end)
rawset_global("game", { HttpGet = function(_, url) calls.fetch = calls.fetch + 1 return NEXT_BODY end })
rawset_global("request", function(o) calls.fetch = calls.fetch + 1 return { StatusCode = 200, Body = NEXT_BODY } end)

local SRC = [===[
--[[
    Luarmor v4 loader - clean rebuild
    ---------------------------------
    Same job as the original 1298 byte stub, without the obfuscation:

      1. look for the bootstrapper in the shared cache folder
      2. validate it (length + marker), compile it, run it
      3. on a miss, download it, validate, cache it, run it with the script id

    Differences from the original, on purpose:
      * cache is validated before it is trusted, not just measured
      * the downloaded body is validated before it is written to disk
      * the real bootstrapper needs User-Agent: Roblox/WinInet on cdn.luarmor.net;
        the original relied on the executor sending it for free
      * a failed cached run falls through to a refetch instead of returning nil
      * the request layer picks whatever the executor actually exposes

    Executor API used: readfile, writefile, makefolder, loadstring,
                       request / http_request / syn.request / http.request, game:HttpGet
]]

local Config = {
    ScriptId  = "81d0bef710f-novend",
    CacheDir  = "static_content_170926",
    InitUrl   = "https://cdn.luarmor.net/v4_init_novendgood.lua",
    UserAgent = "Roblox/WinInet",
    MinBytes  = 2000,
    Marker    = "superflow_bytecode",
}

local G = getgenv and getgenv() or _G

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
    G.http and G.http.request,
    G.http_request
)

local function fetch(url)
    if request then
        local ok, res = pcall(request, {
            Url = url,
            Method = "GET",
            Headers = { ["User-Agent"] = Config.UserAgent },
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

local function readCache(path)
    if not readfile then return nil end
    local ok, data = pcall(readfile, path)
    if ok and type(data) == "string" then return data end
    return nil
end

local function writeCache(path, data)
    if not writefile then return false end
    local ok = pcall(writefile, path, data)
    return ok
end

local function ensureDir(dir)
    if not makefolder then return end
    if isfolder and isfolder(dir) then return end
    pcall(makefolder, dir)
end

-- A real bootstrapper is the 731 KB VM chunk. The kick stub is 327 bytes of
-- plain Lua with no VM table, so length plus marker catches both failure modes.
local function valid(src)
    if type(src) ~= "string" then return false end
    if #src <= Config.MinBytes then return false end
    if not src:find(Config.Marker, 1, true) then return false end
    return true
end

local function run(src, scriptId)
    local chunk, err = compile(src)
    if not chunk then return nil, "compile failed: " .. tostring(err) end
    local ok, result = pcall(chunk, scriptId)
    if not ok then return nil, "bootstrapper error: " .. tostring(result) end
    return result
end

local function load(scriptId, opts)
    scriptId = scriptId or Config.ScriptId
    opts = opts or {}

    local path = Config.CacheDir .. "/init-" .. scriptId .. ".lua"

    if not opts.forceRefresh then
        local cached = readCache(path)
        if valid(cached) then
            local result, err = run(cached, scriptId)
            if result ~= nil then return result, "cache" end
            if not opts.quiet then
                warn("luarmor: cached bootstrapper failed (" .. tostring(err) .. "), refetching")
            end
        end
    end

    ensureDir(Config.CacheDir)

    local url = Config.InitUrl .. (G._ca920af6193 or "")
    local body = fetch(url)
    if not body then
        return nil, "download failed: no response from " .. Config.InitUrl
    end

    if not valid(body) then
        -- the CDN served the "executor not supported" stub
        return nil, "download rejected: server returned a stub (" .. tostring(#body) .. " bytes)"
    end

    writeCache(path, body)
    G.ldrupd8m = body

    local result, err = run(body, scriptId)
    if result == nil then return nil, err end
    return result, "network"
end

-- public surface
local api = {
    Config = Config,
    load = load,
    fetch = fetch,
    valid = valid,
    refresh = function() return load(nil, { forceRefresh = true }) end,
}

G.LuarmorLoader = api
return load()

]===]

local function freshLoad() return assert(loadstring(SRC, "LuarmorLoader"))() end
local function reset() FS = {} calls = { fetch = 0, write = 0, read = 0, folder = 0 } end

local fails = 0
local function check(name, cond, extra)
  if cond then print("PASS  " .. name)
  else fails = fails + 1 print("FAIL  " .. name .. (extra ~= nil and ("  -> " .. tostring(extra)) or "")) end
end

local BOOT = [====[
-- superflow_bytecode (marker so the loader validator accepts this test double)
-- padpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpadpad
local id = ...
return { id = id, ran = true }

]====]
local CACHE_KEY = "static_content_170926/init-81d0bef710f-novend.lua"

-- 1. cold start
reset()
NEXT_BODY = BOOT
local r1, src1 = freshLoad()
check("cold: returns bootstrapper result", type(r1) == "table" and r1.ran == true, r1)
check("cold: script id passed through", type(r1) == "table" and r1.id == "81d0bef710f-novend", r1 and r1.id)
check("cold: source reported as network", src1 == "network", src1)
check("cold: fetched once", calls.fetch == 1, calls.fetch)
check("cold: cache written", calls.write == 1, calls.write)
check("cold: cache path correct", FS[CACHE_KEY] ~= nil)

-- 2. warm start
reset()
FS[CACHE_KEY] = BOOT
local r2, src2 = freshLoad()
check("warm: returns bootstrapper result", type(r2) == "table" and r2.ran == true, r2)
check("warm: source reported as cache", src2 == "cache", src2)
check("warm: no network call", calls.fetch == 0, calls.fetch)

-- 3. corrupt cache
reset()
FS[CACHE_KEY] = "-- junk"
local r3, src3 = freshLoad()
check("corrupt cache: refetches", src3 == "network", src3)
check("corrupt cache: result valid", type(r3) == "table" and r3.ran == true, r3)

-- 4. server returns the kick stub
reset()
NEXT_BODY = "-- If you are seeing this, it means your executor is not supported by Luarmor.\n"
local r4, err4 = freshLoad()
check("stub: returns nil", r4 == nil, r4)
check("stub: error names the stub", type(err4) == "string" and err4:find("stub") ~= nil, err4)
check("stub: nothing written to cache", calls.write == 0, calls.write)

-- 5. forceRefresh ignores a valid cache
reset()
NEXT_BODY = BOOT
FS[CACHE_KEY] = BOOT
local r5 = freshLoad()
local before = calls.fetch
local r5b, src5 = G.LuarmorLoader.refresh()
check("forceRefresh: refetches despite valid cache", calls.fetch == before + 1, calls.fetch - before)
check("forceRefresh: source reported as network", src5 == "network", src5)
check("forceRefresh: still returns a valid result", type(r5b) == "table" and r5b.ran == true, r5b)

-- 6. network failure
reset()
rawset_global("request", function() return nil end)
rawset_global("game", { HttpGet = function() error("offline") end })
local r6, err6 = freshLoad()
check("offline: returns nil", r6 == nil, r6)
check("offline: error names download", type(err6) == "string" and err6:find("download") ~= nil, err6)

print("")
print(fails == 0 and "ALL CHECKS PASSED" or (fails .. " CHECK(S) FAILED"))
