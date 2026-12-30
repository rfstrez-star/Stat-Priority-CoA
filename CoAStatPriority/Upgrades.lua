-- Prévient quand un objet des sacs est meilleur que celui porté.
local ADDON, ns = ...

local MIN_GAIN = 2       -- en % : en dessous, l'écart est dans la marge d'erreur des poids
local MAX_ROWS = 5
local DURATION = 15      -- secondes d'affichage de l'alerte
local WIDTH, HEADER, ROW = 330, 30, 36

-- RECHERCHE -------------------------------------------------------------------
local cache = {}         -- lien -> { stats, loc, blocked }
local announced = {}     -- liens déjà signalés ou portés depuis la connexion

-- Bijoux et reliques valent surtout par leurs effets, que le score ne compte pas :
-- on ne les propose que pour un emplacement vide.
local EFFECT_ITEMS = { INVTYPE_TRINKET = true, INVTYPE_RELIC = true }

-- Renvoie le meilleur objet des sacs pour chaque emplacement, du plus gros gain au
-- plus petit, ou nil si le jeu n'a pas encore chargé les données utiles.
local function FindUpgrades()
  local _, priority = ns.GetActiveSpec()
  if not priority then return nil end
  for slot = 1, 18 do
    local link = GetInventoryItemLink("player", slot)
    if link then
      if not GetItemInfo(link) then return nil end
      announced[link] = true   -- un objet que tu viens de retirer n'est pas une découverte
    end
  end
  local fishing = IsEquippedItemType and IsEquippedItemType("Fishing Poles")

  local bySlot = {}
  for bag = 0, 4 do
    for slot = 1, GetContainerNumSlots(bag) or 0 do
      local link = GetContainerItemLink(bag, slot)
      local loc = link and select(9, GetItemInfo(link))
      if loc and ns.SLOTS[loc] then
        local item = cache[link]
        if not item then
          local stats, _, blocked = ns.ReadItem(link, "SetBagItem", bag, slot)
          item = { stats = stats, loc = loc, blocked = blocked }
          cache[link] = item
        end
        local group = ns.SLOTS[loc][1]
        local r = not item.blocked and not (fishing and (group == 16 or group == 17))
          and ns.Best(ns.Compare(link, item.stats, loc))
        if r and r.pct >= MIN_GAIN and not (EFFECT_ITEMS[loc] and r.name)
            and not (bySlot[group] and bySlot[group].pct >= r.pct) then
          bySlot[group] = { link = link, bag = bag, slot = slot, pct = r.pct, text = r.text, old = r.name }
        end
      end
    end
  end

  local list = {}
  for _, found in pairs(bySlot) do list[#list + 1] = found end
  table.sort(list, function(a, b)
    if a.pct ~= b.pct then return a.pct > b.pct end
    return a.link < b.link
  end)
  return list
end
ns.FindUpgrades = FindUpgrades

-- FENÊTRE D'ALERTE ------------------------------------------------------------
-- "Tooltip" dans tous les noms : voir la note de Panel.lua sur CoA Translate.
local alert
local timeLeft = 0

local function RowEnter(self)
  local f = self.found
  if not f or GetContainerItemLink(f.bag, f.slot) ~= f.link then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetBagItem(f.bag, f.slot)
  GameTooltip:Show()
end

local function Build()
  alert = CreateFrame("Frame", "CoAStatPriorityTooltipAlert", UIParent)
  alert:SetWidth(WIDTH)
  alert:SetHeight(100)
  alert:SetFrameStrata("HIGH")
  alert:SetClampedToScreen(true)
  alert:SetMovable(true)
  alert:EnableMouse(true)
  alert:RegisterForDrag("LeftButton")
  local pos = CoAStatPriorityDB.alertPos
  if pos then alert:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else alert:SetPoint("TOP", UIParent, "TOP", 0, -160) end
  alert:SetScript("OnDragStart", alert.StartMoving)
  alert:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relative, x, y = self:GetPoint()
    CoAStatPriorityDB.alertPos = { point, relative, x, y }
  end)

  local close = CreateFrame("Button", nil, alert, "UIPanelCloseButton")
  if StrezStyle then
    StrezStyle.Fond(alert)
    StrezStyle.Croix(close)
    close:SetPoint("TOPRIGHT", -5, -5)
  else
    alert:SetBackdrop({
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    close:SetPoint("TOPRIGHT", 2, 2)
  end
  close:SetScript("OnClick", function() alert:Hide() end)

  alert.title = alert:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  alert.title:SetPoint("TOPLEFT", 10, -10)
  alert.rows = {}
  -- L'alerte reste affichée tant que la souris est dessus.
  alert:SetScript("OnUpdate", function(self, elapsed)
    if MouseIsOver(self) then return end
    timeLeft = timeLeft - elapsed
    if timeLeft <= 0 then self:Hide() end
  end)
end

local function Label(row, font, width, justify)
  local fs = row:CreateFontString(nil, "OVERLAY", font)
  fs:SetWidth(width)
  fs:SetHeight(14)
  fs:SetJustifyH(justify)
  return fs
end

local function Row(i)
  local row = alert.rows[i]
  if row then return row end
  row = CreateFrame("Frame", "CoAStatPriorityTooltipAlertRow" .. i, alert)
  row:SetWidth(WIDTH - 20)
  row:SetHeight(ROW)
  row:SetPoint("TOPLEFT", alert, "TOPLEFT", 10, -HEADER - (i - 1) * ROW)
  row:EnableMouse(true)
  row:SetScript("OnEnter", RowEnter)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetWidth(30)
  row.icon:SetHeight(30)
  row.icon:SetPoint("LEFT")
  row.name = Label(row, "GameFontHighlight", WIDTH - 140, "LEFT")
  row.name:SetPoint("TOPLEFT", 36, -3)
  row.gain = Label(row, "GameFontHighlight", 80, "RIGHT")
  row.gain:SetPoint("TOPRIGHT", 0, -3)
  row.gain:SetTextColor(0.2, 1, 0.2)
  row.old = Label(row, "GameFontDisableSmall", WIDTH - 60, "LEFT")
  row.old:SetPoint("TOPLEFT", 36, -18)
  alert.rows[i] = row
  return row
end

local function Display(list)
  if not alert then Build() end
  local count = math.min(#list, MAX_ROWS)
  alert.title:SetText(#list == 1 and "Un objet de tes sacs est meilleur"
    or #list .. " objets de tes sacs sont meilleurs")
  for i = 1, count do
    local row, found = Row(i), list[i]
    local name, _, quality, _, _, _, _, _, _, texture = GetItemInfo(found.link)
    row.found = found
    row.icon:SetTexture(texture)
    row.name:SetText(ns.Translate(name or "?"))
    local r, g, b = GetItemQualityColor(quality or 1)
    row.name:SetTextColor(r, g, b)
    row.gain:SetText(found.text)
    row.old:SetText(found.old and "face à " .. ns.Translate(found.old) or "emplacement vide")
    row:Show()
  end
  for i = count + 1, #alert.rows do alert.rows[i]:Hide() end
  alert:SetHeight(HEADER + count * ROW + 8)
  alert:Show()
end

function ns.ShowUpgrades()
  local list = FindUpgrades()
  if not list then return ns.Print("choisis une spécialisation, ou réessaie dans quelques secondes.") end
  if #list == 0 then
    if alert then alert:Hide() end
    return ns.Print("rien de mieux dans tes sacs que ce que tu portes.")
  end
  for _, found in ipairs(list) do announced[found.link] = true end
  timeLeft = DURATION
  Display(list)
end

-- SURVEILLANCE ----------------------------------------------------------------
local spec   -- spé de la dernière recherche

local function SpecKey()
  local info = ns.GetActiveSpec()
  return info and tostring(info.Class) .. ":" .. tostring(info.Spec)
end

local function Check()
  local list = FindUpgrades()
  if not list then return false end
  spec = SpecKey()
  if CoAStatPriorityDB.alert == false then return true end
  local fresh = {}
  for _, found in ipairs(list) do
    if not announced[found.link] then
      announced[found.link] = true
      fresh[#fresh + 1] = found
    end
  end
  if #fresh > 0 then timeLeft = DURATION end
  if alert and alert:IsShown() then
    -- Déjà ouverte : on la tient à jour, un objet équipé en disparaît.
    if #list > 0 then Display(list) else alert:Hide() end
  elseif #fresh > 0 then
    Display(fresh)
  end
  return true
end

local watcher = CreateFrame("Frame")
watcher:Hide()
local delay, tries = 0, 0

-- Regroupe les événements : un butin en déclenche plusieurs d'affilée.
local function Schedule(seconds)
  delay, tries = seconds, 0
  watcher:Show()
end

watcher:SetScript("OnUpdate", function(self, elapsed)
  delay = delay - elapsed
  if delay > 0 then return end
  self:Hide()
  if InCombatLockdown() then return end   -- repris à la fin du combat
  if not Check() and tries < 5 then
    tries = tries + 1
    delay = 3
    self:Show()
  end
end)

local ready = false
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE", "UNIT_INVENTORY_CHANGED", "PLAYER_REGEN_ENABLED",
    "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "ASCENSION_CA_SPECIALIZATION_ACTIVE_ID_CHANGED" }) do
  watcher:RegisterEvent(event)
end
watcher:SetScript("OnEvent", function(_, event, unit)
  if event == "UNIT_INVENTORY_CHANGED" and unit ~= "player" then return end
  if event == "PLAYER_ENTERING_WORLD" then
    ready = true
    return Schedule(5)     -- laisse au jeu le temps de charger les objets
  end
  if not ready then return end
  if event == "PLAYER_LEVEL_UP" or event == "SKILL_LINES_CHANGED" then
    cache = {}             -- un objet interdit a pu devenir portable
  elseif event == "ASCENSION_CA_SPECIALIZATION_ACTIVE_ID_CHANGED" then
    if SpecKey() ~= spec then spec, cache, announced = SpecKey(), {}, {} end
  end
  if not watcher:IsShown() then Schedule(1) end
end)
