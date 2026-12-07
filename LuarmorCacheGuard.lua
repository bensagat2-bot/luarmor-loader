--[[
    Luarmor cache guard
    -------------------
    Does not replace the loader. The bootstrapper hashes the loader source and
    refuses anything that is not Luarmor's own bytes ("This loader code is
    outdated"), so a rebuilt loader can never be the entry point.

    What this does is fix the one real weakness in the original: it never
    validated what it downloaded, so a 328 byte "executor not supported" stub
    could end up in the cache and stay there. This removes a poisoned entry,
    then runs the genuine loader untouched.
]]

local CACHE_FILE = "static_content_170926/init-81d0bef710f-novend.lua"
local LOADER_URL = "https://api.luarmor.net/files/v4/loaders/ff2f66df8811e8d694770d532d0a0d1f.lua"

local ok, src = pcall(readfile, CACHE_FILE)
if ok and type(src) == "string" then
    local healthy = #src > 2000 and src:find("superflow_bytecode", 1, true) ~= nil
    if not healthy then
        pcall(delfile, CACHE_FILE)
        warn("luarmor: removed a bad cache entry (" .. tostring(#src) .. " bytes)")
    end
end

return loadstring(game:HttpGet(LOADER_URL))()
