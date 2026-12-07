--[[
    Luarmor v4 loader - byte-faithful rebuild
    ----------------------------------------
    The original 1298 byte stub with names instead of letters, and nothing else.
    No pcall around the bootstrapper, no wrapper function, no extra globals,
    no added validation. It returns from the top level of the chunk exactly like
    the original does, because the bootstrapper inspects its caller.

    Use this one if the hardened build trips State294.
]]

_bsdata0 = {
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

local CACHE_DIR = "static_content_170926"
local CACHE_ID  = "81d0bef710f-novend"
local CACHE_FILE = CACHE_DIR .. "/init-" .. CACHE_ID .. ".lua"

local cached
pcall(function() cached = readfile(CACHE_FILE) end)

local entry
if cached and #cached > 2000 then
    entry = loadstring(cached)
else
    entry = nil
end

if entry then
    return entry()
else
    pcall(makefolder, CACHE_DIR)
    local src = game:HttpGet("https://cdn.luarmor.net/v4_init_novendgood.lua" .. (_ca920af6193 or ""))
    writefile(CACHE_FILE, src)
    ldrupd8m = src
    return loadstring(src)(CACHE_ID)
end
