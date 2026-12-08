-- Ajoute a Places_Storytale.lua les places des PNJ relevees en jeu par Storytale
-- (DialogueWheelE_NpcPlaces, dans le fichier de sauvegarde de Storytale).
-- Usage : texlua tools/merge_places.lua <Storytale.lua des SavedVariables> <HeightCam.lua de Storytale>
local svPath, camPath = arg[1], arg[2]
local out = "Places_Storytale.lua"

-- Sauvegardes de Storytale
local env = {}
local chunk = assert(loadfile(svPath, "t", env))
chunk()
local places = env.DialogueWheelE_NpcPlaces
if type(places) ~= "table" and type(env.DialogueWheelE_Extra) == "table" then places = env.DialogueWheelE_Extra.NpcPlaces end
if type(places) ~= "table" then print("aucun releve dans les sauvegardes") os.exit(0) end

-- Meme calcul que dans le jeu : HeightCam.lua charge avec le strict necessaire.
DWE = {}
-- (cadre factice : toute methode appelee ne fait rien)
local Stub
Stub = function() return setmetatable({}, { __index = function() return function() return Stub() end end }) end
CreateFrame = Stub
DialogueWheelE_NpcPlaces = places
dofile(camPath)

-- Places deja connues
local known, names = {}, {}
local f = io.open(out, "r")
if f then
    for line in f:lines() do
        local id, rest, name = line:match("^P%[(%d+)%] = \"([^\"]*)\"%s*%-%-%s*(.*)$")
        if id then known[tonumber(id)] = rest; names[tonumber(id)] = name end
    end
    f:close()
end
local added = 0
for key, e in pairs(places) do
    local id, map = key:match("^(%d+):(%d+)$")
    id, map = tonumber(id), tonumber(map)
    -- Plusieurs PNJ sous le meme numero (gardes, emissaires...) : les releves sont regroupes par
    -- lieu (place du joueur a moins de GROUP metres), une place par groupe (Nearyn 08/12).
    local GROUP = 25
    local groups = {}
    for _, r in ipairs(e.r or {}) do
        local g
        for _, q in ipairs(groups) do
            if (r.x - q.x) ^ 2 + (r.y - q.y) ^ 2 <= GROUP * GROUP then g = q break end
        end
        if not g then g = { x = r.x, y = r.y, n = 0 }; groups[#groups + 1] = g end
        g.x, g.y, g.n = (g.x * g.n + r.x) / (g.n + 1), (g.y * g.n + r.y) / (g.n + 1), g.n + 1
    end
    local found, hows = {}, {}
    for _, g in ipairs(groups) do
        local x, y, how = DWE.NpcPlaceEstimate(id, map, g.x, g.y)
        if x then found[#found + 1] = string.format("%d %.1f %.1f", map, x, y); hows[how] = true end
    end
    if #found > 0 then
        local parts = {}
        for m, a, b in (known[id] or ""):gmatch("(%d+) (%-?[%d%.]+) (%-?[%d%.]+)") do
            if tonumber(m) ~= map then parts[#parts + 1] = m .. " " .. a .. " " .. b end
        end
        for _, f in ipairs(found) do parts[#parts + 1] = f end
        if not known[id] then added = added + 1 end
        known[id] = table.concat(parts, " ")
        local hl = {}
        for h in pairs(hows) do hl[#hl + 1] = h end
        table.sort(hl)
        names[id] = string.format("%s (%d releve(s), %d place(s), %s)", tostring(e.n or "?"), #e.r, #found, table.concat(hl, "/"))
    end
end
local ids = {}
for id in pairs(known) do ids[#ids + 1] = id end
table.sort(ids)
f = assert(io.open(out, "w"))
f:write("-- Storytale Heights : places de PNJ relevees en jeu par Nearyn (absents des autres donnees).\n")
f:write("-- \"carte x y\" (comme UnitPosition), plusieurs cartes a la suite. Tous droits reserves.\n")
f:write("StorytaleHeightsPlaces = StorytaleHeightsPlaces or {}\n")
f:write("local P = StorytaleHeightsPlaces\n")
for _, id in ipairs(ids) do
    f:write(string.format("P[%d] = \"%s\" -- %s\n", id, known[id], names[id] or ""))
end
f:close()
print(string.format("%d PNJ en tout, %d nouveau(x)", #ids, added))
