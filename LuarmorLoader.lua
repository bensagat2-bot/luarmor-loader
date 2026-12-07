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
