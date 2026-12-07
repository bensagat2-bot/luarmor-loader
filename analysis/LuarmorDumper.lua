--[[
    Luarmor V4 - loadstring dumper
    ------------------------------
    Run this BEFORE the loader, in the same executor session.

    The VM cannot compile Lua - there is no loadstring or load in its primitive
    table (see analysis/vm_core.md, section 6). Everything it decrypts has to be
    compiled by the executor, so the plaintext passes through the global
    loadstring in the clear. This replaces that global.

    Result: luarmor_dump_1.lua, luarmor_dump_2.lua, ... in the executor's
    workspace folder. The last one is normally the script body.
]]

local saved = 0
local real = loadstring or load

if type(real) ~= "function" then
    warn("[dumper] this executor has no loadstring - nothing to hook")
    return
end

local function dump(src, name)
    if type(src) ~= "string" then return end
    if #src < 200 then return end          -- skip fragments, keep real chunks

    saved = saved + 1
    local path = "luarmor_dump_" .. saved .. ".lua"
    pcall(writefile, path, src)

    local head = src:match("^[^\n]*") or ""
    warn(("[dumper] #%d  %d bytes  name=%s  -> %s  | %s")
        :format(saved, #src, tostring(name), path, head:sub(1, 60)))
end

local function wrapper(src, name)
    dump(src, name)
    return real(src, name)
end

-- Luarmor resolves globals through getfenv(), so the name is what matters,
-- not a hook on the C closure.
pcall(function() getgenv().loadstring = wrapper end)
pcall(function() getgenv().load = wrapper end)
pcall(function() loadstring = wrapper end)
pcall(function() load = wrapper end)

warn("[dumper] armed - " .. tostring(saved) .. " dumps so far. Now run the loader.")
