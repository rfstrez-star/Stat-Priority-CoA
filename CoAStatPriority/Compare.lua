-- Compare l'objet survolé à l'objet porté et ajoute le gain en % dans l'infobulle.
local ADDON, ns = ...

-- POIDS ---------------------------------------------------------------------
-- Rang 1 = 1, puis -15 % par rang. Ce sont des estimations tirées de l'ordre de
-- Data.lua, pas des valeurs simulées.
local RANK_STEP = 0.85
-- Un point de chaque stat n'a pas le même "prix" sur un objet (2 points de
-- puissance d'attaque pour 1 de Force, etc.) : on ramène tout à la même échelle.
local POINT_VALUE = {
  ATTACK_POWER = 0.5, SPELL_POWER = 0.85, STAMINA = 0.67, MP5 = 2,
  BLOCK_VALUE = 0.5, SPELL_PEN = 0.8, ARMOR = 0.05,
}
local UNLISTED_PRIMARY = 0.6   -- stat principale du jeu absente de la liste
local MIN_STAMINA = 0.1

local function BuildWeights(info, priority)
  local w, caps = {}, {}
  local kind = ns.GetKind(priority)
  for i, rank in ipairs(priority) do
    for _, stat in ipairs(rank) do
      local value = RANK_STEP ^ (i - 1) * (POINT_VALUE[stat] or 1)
      if rank.cap then caps[stat] = ns.GetCap(stat, kind) end
      w[stat] = value
    end
  end
  for _, stat in ipairs(info.PrimaryStats or {}) do
    local key = tostring(stat):upper()
    if key ~= "NONE" and not w[key] then w[key] = UNLISTED_PRIMARY * (POINT_VALUE[key] or 1) end
  end
  if not ns.HasMana() then w.MP5 = nil end
  if not w.STAMINA then w.STAMINA = MIN_STAMINA end
  -- Les objets n'ont qu'un seul "score de toucher", commun aux coups et aux sorts.
  local hitStat = (w.SPELL_HIT and (not w.HIT or w.SPELL_HIT > w.HIT)) and "SPELL_HIT" or "HIT"
  w.HIT = w[hitStat]
  caps.HIT = caps[hitStat]
  w.MELEE_DPS = kind == "melee" and 3 or kind == "ranged" and 1 or 0
  w.RANGED_DPS = kind == "ranged" and 3 or kind == "melee" and 0.3 or 0
  return w, caps
end
ns.BuildWeights = BuildWeights

-- LECTURE DES STATS -----------------------------------------------------------
local PHRASES = {
  ["strength"] = "STRENGTH", ["agility"] = "AGILITY", ["stamina"] = "STAMINA",
  ["intellect"] = "INTELLECT", ["spirit"] = "SPIRIT", ["armor"] = "ARMOR",
  ["spell power"] = "SPELL_POWER", ["attack power"] = "ATTACK_POWER",
  ["damage and healing done by magical spells and effects"] = "SPELL_POWER",
  ["damage and healing done by magical spells"] = "SPELL_POWER",
  ["damage done by magical spells and effects"] = "SPELL_POWER",
  ["critical strike"] = "CRIT", ["spell critical strike"] = "CRIT",
  ["melee critical strike"] = "CRIT", ["ranged critical strike"] = "CRIT", ["crit"] = "CRIT",
  ["hit"] = "HIT", ["spell hit"] = "HIT", ["melee hit"] = "HIT", ["ranged hit"] = "HIT",
  ["haste"] = "HASTE", ["spell haste"] = "HASTE", ["melee haste"] = "HASTE", ["ranged haste"] = "HASTE",
  ["expertise"] = "EXPERTISE", ["armor penetration"] = "ARMOR_PEN",
  ["spell penetration"] = "SPELL_PEN", ["defense"] = "DEFENSE", ["dodge"] = "DODGE",
  ["parry"] = "PARRY", ["block"] = "BLOCK", ["shield block"] = "BLOCK",
  ["block value"] = "BLOCK_VALUE", ["block value of your shield"] = "BLOCK_VALUE",
  -- Affichées dans le détail, mais sans poids dans le score.
  ["resilience"] = "RESILIENCE", ["pve power"] = "PVE_POWER", ["pvp power"] = "PVP_POWER",
  ["fire resistance"] = "FIRE_RES", ["nature resistance"] = "NATURE_RES",
  ["frost resistance"] = "FROST_RES", ["shadow resistance"] = "SHADOW_RES",
  ["arcane resistance"] = "ARCANE_RES",
  ["mana every 5 seconds"] = "MP5", ["mana every 5 sec"] = "MP5",
  ["mana per 5 sec"] = "MP5", ["mana per 5 seconds"] = "MP5",
}
-- Clés de GetItemStats : secours si le texte n'est pas en anglais.
local GLOBAL_KEYS = {
  ITEM_MOD_STRENGTH_SHORT = "STRENGTH", ITEM_MOD_AGILITY_SHORT = "AGILITY",
  ITEM_MOD_STAMINA_SHORT = "STAMINA", ITEM_MOD_INTELLECT_SHORT = "INTELLECT",
  ITEM_MOD_SPIRIT_SHORT = "SPIRIT", RESISTANCE0_NAME = "ARMOR",
  ITEM_MOD_SPELL_POWER_SHORT = "SPELL_POWER", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SPELL_POWER",
  ITEM_MOD_ATTACK_POWER_SHORT = "ATTACK_POWER", ITEM_MOD_CRIT_RATING_SHORT = "CRIT",
  ITEM_MOD_CRIT_SPELL_RATING_SHORT = "CRIT", ITEM_MOD_CRIT_MELEE_RATING_SHORT = "CRIT",
  ITEM_MOD_HIT_RATING_SHORT = "HIT", ITEM_MOD_HIT_SPELL_RATING_SHORT = "HIT",
  ITEM_MOD_HIT_MELEE_RATING_SHORT = "HIT", ITEM_MOD_HASTE_RATING_SHORT = "HASTE",
  ITEM_MOD_HASTE_SPELL_RATING_SHORT = "HASTE", ITEM_MOD_EXPERTISE_RATING_SHORT = "EXPERTISE",
  ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT = "ARMOR_PEN", ITEM_MOD_SPELL_PENETRATION_SHORT = "SPELL_PEN",
  ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEFENSE", ITEM_MOD_DODGE_RATING_SHORT = "DODGE",
  ITEM_MOD_PARRY_RATING_SHORT = "PARRY", ITEM_MOD_BLOCK_RATING_SHORT = "BLOCK",
  ITEM_MOD_RESILIENCE_RATING_SHORT = "RESILIENCE", RESISTANCE2_NAME = "FIRE_RES",
  RESISTANCE3_NAME = "NATURE_RES", RESISTANCE4_NAME = "FROST_RES",
  RESISTANCE5_NAME = "SHADOW_RES", RESISTANCE6_NAME = "ARCANE_RES",
  ITEM_MOD_BLOCK_VALUE_SHORT = "BLOCK_VALUE", ITEM_MOD_POWER_REGEN0_SHORT = "MP5",
  ITEM_MOD_MANA_REGENERATION_SHORT = "MP5", ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "DPS",
}

local function Add(stats, phrase, amount)
  phrase = phrase:gsub("^%s+", ""):gsub("^your ", ""):gsub("^the ", ""):gsub("[%s%.]+$", "")
  phrase = phrase:gsub(" rating$", ""):gsub(" rating %(.-%)$", "")
  amount = tonumber(amount)
  if phrase == "all stats" then
    for _, s in ipairs({ "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT" }) do
      stats[s] = (stats[s] or 0) + amount
    end
  elseif PHRASES[phrase] then
    local s = PHRASES[phrase]
    stats[s] = (stats[s] or 0) + amount
  end
end

-- Ajoute à stats ce que contient une ligne d'infobulle (texte anglais du client).
local function ParseLine(text, stats)
  text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("(%d),(%d%d%d)", "%1%2"):lower()
  local dps = text:match("^%(([%d%.]+) damage per second%)")
  if dps then stats.DPS = tonumber(dps) return end
  local armor = text:match("^(%d+) armor$")
  if armor then stats.ARMOR = (stats.ARMOR or 0) + tonumber(armor) return end
  local block = text:match("^(%d+) block$")
  if block then stats.BLOCK_VALUE = (stats.BLOCK_VALUE or 0) + tonumber(block) return end

  local equip = text:match("^equip:%s*(.+)$")
  local body = equip or text
  if body:find("^[%+%-]%d") then
    -- "+12 stamina", "+10 attack power and +5 hit rating"
    for amount, phrase in body:gmatch("([%+%-]%d+) ([^%+/,]+)") do
      Add(stats, (phrase:gsub("%s+and%s*$", ""):gsub("%s+$", "")), amount)
    end
  elseif equip then
    -- Les effets temporaires et déclenchés ne sont pas des stats permanentes.
    if equip:find("for %d+ sec") or equip:find("chance") or equip:find("when ") then return end
    local mana = equip:match("^restores (%d+) mana per 5 sec") or equip:match("^restores (%d+) mana every 5 sec")
    if mana then stats.MP5 = (stats.MP5 or 0) + tonumber(mana) return end
    local phrase, amount, after = equip:match("^%a+s (.-) by up to (%d+)(.?)")
    if not phrase then phrase, amount, after = equip:match("^%a+s (.-) by (%d+)(.?)") end
    if phrase and after ~= "%" then Add(stats, phrase, amount) end
  end
end
ns.ParseLine = ParseLine

local function IsRed(fs)
  local r, g, b = fs:GetTextColor()
  return r and r > 0.9 and g < 0.2 and b < 0.2
end

-- Renvoie les stats lues, true si l'emplacement ou le type est en rouge (non équipable),
-- et true si une ligne quelconque est en rouge (niveau ou classe requis, par exemple).
local function ReadTooltip(tip, link, slotText)
  local stats, unusable, anyRed = {}, false, false
  local name = tip:GetName()
  for i = 2, tip:NumLines() do
    local left, right = _G[name .. "TextLeft" .. i], _G[name .. "TextRight" .. i]
    local text = left and left:GetText()
    if text then
      ParseLine(text, stats)
      if IsRed(left) or (right and right:IsShown() and right:GetText() and IsRed(right)) then
        anyRed = true
        if slotText and text == slotText then unusable = true end
      end
    end
  end
  if not next(stats) and GetItemStats then
    for key, value in pairs(GetItemStats(link) or {}) do
      local s = GLOBAL_KEYS[key]
      if s and type(value) == "number" then stats[s] = (stats[s] or 0) + value end
    end
  end
  return stats, unusable, anyRed
end

-- OBJETS PORTÉS ---------------------------------------------------------------
local scan = CreateFrame("GameTooltip", "CoAStatPriorityScan", UIParent, "GameTooltipTemplate")
local equipped = {}   -- emplacement -> { link, stats }

local function GetEquipped(slot)
  local link = GetInventoryItemLink("player", slot)
  if not link then return nil end
  local e = equipped[slot]
  if e and e.link == link then return e end
  scan:SetOwner(UIParent, "ANCHOR_NONE")
  scan:ClearLines()
  scan:SetInventoryItem("player", slot)
  e = { link = link, stats = ReadTooltip(scan, link), loc = select(9, GetItemInfo(link)) }
  scan:Hide()
  equipped[slot] = e
  return e
end

-- Lit un objet là où il se trouve : method = "SetBagItem" (sac, case) ou "SetLootItem" (case).
-- Mêmes valeurs de retour que ReadTooltip.
function ns.ReadItem(link, method, ...)
  local loc = select(9, GetItemInfo(link))
  scan:SetOwner(UIParent, "ANCHOR_NONE")
  scan:ClearLines()
  scan[method](scan, ...)
  local stats, unusable, blocked = ReadTooltip(scan, link, _G[loc])
  scan:Hide()
  return stats, unusable, blocked
end

-- SCORE -------------------------------------------------------------------------
-- others : score déjà apporté par le reste de l'équipement (pour les plafonds).
local function Score(stats, w, caps, slot, others)
  local total = 0
  for stat, value in pairs(stats) do
    if stat == "DPS" then
      total = total + value * (slot == 18 and w.RANGED_DPS or w.MELEE_DPS) * (slot == 17 and 0.5 or 1)
    elseif w[stat] then
      local room = others[stat]
      if room and value > room then value = room end
      total = total + value * w[stat]
    end
  end
  return total
end

-- Points encore utiles avant le plafond, sans compter l'objet remplacé.
local function CapRoom(caps, oldStats)
  local room = {}
  for stat, cap in pairs(caps) do
    if stat == "HIT" or stat == "EXPERTISE" then
      local rating, bonus = GetCombatRating(cap[1]) or 0, GetCombatRatingBonus(cap[1]) or 0
      if rating > 0 and bonus > 0 then
        -- L'expertise se compte en points de 0,25 %.
        local target = stat == "EXPERTISE" and cap[2] / 0.25 or cap[2] - cap[3]
        room[stat] = math.max(0, target * rating / bonus - (rating - (oldStats[stat] or 0)))
      end
    end
  end
  return room
end

-- Différences entre deux objets, les stats les plus utiles à la spé d'abord.
local function Deltas(new, old, w)
  local list, seen = {}, {}
  for _, t in ipairs({ new, old }) do
    for stat in pairs(t) do
      local diff = (new[stat] or 0) - (old[stat] or 0)
      if not seen[stat] and math.abs(diff) >= 0.05 then
        list[#list + 1] = { stat = stat, diff = diff }
      end
      seen[stat] = true
    end
  end
  table.sort(list, function(a, b)
    local wa, wb = w[a.stat] or 0, w[b.stat] or 0
    if wa ~= wb then return wa > wb end
    return a.stat < b.stat
  end)
  return list
end

local SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 },
  INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
  INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
  INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
  INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
  INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

ns.SLOTS = SLOTS

-- Renvoie une liste de { text = gain, pct = nombre, name = objet remplacé, sign = -1/0/1 }.
function ns.Compare(link, stats, loc)
  local slots = SLOTS[loc]
  local info, priority = ns.GetActiveSpec()
  if not slots or not priority then return nil end
  local w, caps = BuildWeights(info, priority)

  local main, off = GetEquipped(16), GetEquipped(17)
  if loc == "INVTYPE_WEAPON" and off and (off.loc == "INVTYPE_WEAPON" or off.loc == "INVTYPE_WEAPONOFFHAND") then
    slots = { 16, 17 }
  end
  for _, slot in ipairs(slots) do
    local e = GetEquipped(slot)
    if e and e.link == link then return nil end   -- c'est l'objet déjà porté
  end
  if slots[1] == 17 and main and main.loc == "INVTYPE_2HWEAPON" then
    return { { note = "Tu portes une arme à deux mains : pas de comparaison." } }
  end

  local results = {}
  for _, slot in ipairs(slots) do
    local old, oldStats, name = GetEquipped(slot), {}, nil
    if old then
      name = GetItemInfo(old.link)
      for s, v in pairs(old.stats) do oldStats[s] = v end
    end
    local room = CapRoom(caps, oldStats)
    local oldScore = Score(oldStats, w, caps, slot, room)
    local replaced = oldStats
    if loc == "INVTYPE_2HWEAPON" and off then
      -- Une arme à deux mains remplace aussi la main gauche.
      local both = {}
      for s, v in pairs(oldStats) do both[s] = v end
      for s, v in pairs(off.stats) do if s ~= "DPS" then both[s] = (both[s] or 0) + v end end
      room = CapRoom(caps, both)
      replaced = both
      oldScore = Score(both, w, caps, slot, room)
        + (off.stats.DPS or 0) * w.MELEE_DPS * 0.5
      name = (name and name .. " + " or "") .. (GetItemInfo(off.link) or "main gauche")
    end
    local newScore = Score(stats, w, caps, slot, room)
    local r = { name = name, old = oldScore, new = newScore,
      deltas = name and Deltas(stats, replaced, w) or {} }
    if oldScore <= 0 and newScore <= 0 then
      r.sign, r.pct, r.text = 0, 0, "aucune stat utile à ta spé"
    elseif oldScore <= 0 then
      r.sign, r.pct, r.text = 1, 100, "+100 %"
    else
      local pct = (newScore - oldScore) / oldScore * 100
      local rounded = math.floor(math.abs(pct) * 10 + 0.5) / 10
      r.pct = pct
      r.sign = rounded == 0 and 0 or (pct > 0 and 1 or -1)
      if rounded > 999 then r.text = "+999 % ou plus"
      else
        r.text = (r.sign > 0 and "+" or r.sign < 0 and "-" or "")
          .. (("%.1f"):format(rounded):gsub("%.", ",")) .. " %"
      end
    end
    results[#results + 1] = r
  end
  return results
end

-- Le meilleur des résultats de ns.Compare (deux anneaux, par exemple), ou nil.
function ns.Best(results)
  local best
  for _, r in ipairs(results or {}) do
    if r.pct and (not best or r.pct > best.pct) then best = r end
  end
  return best
end

-- INFOBULLES ----------------------------------------------------------------------
local UNUSABLE = "non portable"
ns.UNUSABLE = UNUSABLE
local COLORS = { [-1] = { 1, 0.3, 0.3 }, [0] = { 0.8, 0.8, 0.8 }, [1] = { 0.2, 1, 0.2 } }
ns.COLORS = COLORS
local pending = {}   -- infobulle -> { link, stats, loc }

-- 1er passage, avant les addons de traduction : on lit le texte d'origine.
local function ReadHook(tip)
  pending[tip] = nil
  local _, link = tip:GetItem()
  if not link then return end
  local loc = select(9, GetItemInfo(link))
  if not SLOTS[loc] then return end
  local stats, unusable = ReadTooltip(tip, link, _G[loc])
  -- Survol d'un objet porté : l'infobulle du jeu est la source la plus sûre.
  for _, slot in ipairs(loc == "INVTYPE_WEAPON" and { 16, 17 } or SLOTS[loc]) do
    if GetInventoryItemLink("player", slot) == link then
      equipped[slot] = { link = link, stats = stats, loc = loc }
    end
  end
  pending[tip] = { link = link, stats = stats, loc = loc, unusable = unusable }
end

local function DeltaText(d)
  local amount = d.stat == "DPS" and ("%.1f"):format(math.abs(d.diff)):gsub("%.", ",")
    or tostring(math.floor(math.abs(d.diff) + 0.5))
  return (d.diff > 0 and "|cff33ff33+" or "|cffff4d4d-") .. amount .. "|r "
    .. (ns.STAT_NAMES[d.stat] or d.stat)
end

-- Nom français si l'addon CoA Translate est là, sinon nom d'origine.
local function Translate(name)
  if CoAFR and CoAFR.Traduire and CoAFR.reglages and CoAFR.reglages.actif then
    local ok, fr = pcall(CoAFR.Traduire, name, "objet")
    if ok and type(fr) == "string" then return fr end
  end
  return name
end

ns.Translate = Translate

-- 2e passage, après eux : on ajoute nos lignes.
local function WriteHook(tip)
  local p = pending[tip]
  pending[tip] = nil
  if not p or tip.coaStatDone or (CoAStatPriorityDB and CoAStatPriorityDB.tooltip == false) then return end
  local results = ns.Compare(p.link, p.stats, p.loc)
  if not results then return end
  tip.coaStatDone = true
  if p.unusable then
    tip:AddDoubleLine("Gain pour ta spé :", UNUSABLE, 1, 0.82, 0, 0.6, 0.6, 0.6)
    tip:Show()
    return
  end
  for _, r in ipairs(results) do
    if r.note then
      tip:AddLine(r.note, 0.6, 0.6, 0.6)
    else
      local c = COLORS[r.sign]
      tip:AddDoubleLine("Gain pour ta spé :", r.text, 1, 0.82, 0, c[1], c[2], c[3])
      tip:AddLine("  " .. (r.name and "face à " .. Translate(r.name) or "emplacement vide"), 0.6, 0.6, 0.6)
      -- Deux changements par ligne pour garder une bulle compacte.
      for i = 1, #r.deltas, 2 do
        tip:AddDoubleLine("  " .. DeltaText(r.deltas[i]),
          r.deltas[i + 1] and DeltaText(r.deltas[i + 1]) or " ", 1, 1, 1, 1, 1, 1)
      end
    end
  end
  tip:Show()
end

local TIPS = { GameTooltip, ItemRefTooltip }
for _, tip in ipairs(TIPS) do
  tip:HookScript("OnTooltipSetItem", ReadHook)
  tip:HookScript("OnTooltipCleared", function(self)
    self.coaStatDone = nil
    pending[self] = nil
  end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("UNIT_INVENTORY_CHANGED")
events:RegisterEvent("PLAYER_LEVEL_UP")
local hooked
events:SetScript("OnEvent", function(self, event, unit)
  if event == "UNIT_INVENTORY_CHANGED" and unit ~= "player" then return end
  equipped = {}
  if event == "PLAYER_ENTERING_WORLD" and not hooked then
    hooked = true
    for _, tip in ipairs(TIPS) do tip:HookScript("OnTooltipSetItem", WriteHook) end
  end
end)
