-- Affiche le gain sur chaque ligne de la fenêtre de butin, sans survol.
local ADDON, ns = ...

-- Texte et couleur à afficher pour une case du butin, ou nil. Deuxième valeur :
-- true si le jeu n'a pas encore chargé l'objet.
local function GainFor(slot)
  local link = slot and LootSlotIsItem(slot) and GetLootSlotLink(slot)
  if not link then return nil end
  if not GetItemInfo(link) then return nil, true end
  local loc = select(9, GetItemInfo(link))
  if not ns.SLOTS[loc] then return nil end
  local stats, unusable = ns.ReadItem(link, "SetLootItem", slot)
  local best = ns.Best(ns.Compare(link, stats, loc))
  if not best then return nil end
  if unusable then return { ns.UNUSABLE, 0.6, 0.6, 0.6 } end
  if best.sign == 0 and best.new <= 0 then return { "inutile", 0.6, 0.6, 0.6 } end
  local c = ns.COLORS[best.sign]
  return { best.text, c[1], c[2], c[3] }
end

local function UpdateButton(button, name)
  local gain, loading
  if button:IsShown() and not (CoAStatPriorityDB and CoAStatPriorityDB.tooltip == false) then
    gain, loading = GainFor(button.slot)
  end
  local fs = button.coaStatGain
  if not gain then
    if fs then fs:Hide() end
    return loading
  end
  if not fs then
    fs = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetJustifyH("RIGHT")
    button.coaStatGain = fs
  end
  -- En bas à droite du nom, dont la largeur dépend de l'interface (DragonUI ou d'origine).
  local text = _G[name .. "Text"]
  fs:ClearAllPoints()
  fs:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 8 + (text and text:GetWidth() or 93), -1)
  fs:SetText(gain[1])
  fs:SetTextColor(gain[2], gain[3], gain[4])
  fs:Show()
end

local function UpdateAll()
  local loading = false
  for i = 1, LOOTFRAME_NUMBUTTONS or 4 do
    local name = "LootButton" .. i
    if _G[name] and UpdateButton(_G[name], name) then loading = true end
  end
  -- DragonUI remplace les pages par ses propres lignes à partir de la quatrième.
  for i = LOOTFRAME_NUMBUTTONS or 4, GetNumLootItems() do
    local name = "DragonUILootRow" .. i
    if _G[name] and UpdateButton(_G[name], name) then loading = true end
  end
  return loading
end

-- Le calcul attend l'image suivante : l'interface a alors fini de placer ses lignes.
local watcher = CreateFrame("Frame")
watcher:Hide()
local delay, tries = 0, 0
local function Schedule()
  delay, tries = 0, 0
  watcher:Show()
end
watcher:SetScript("OnUpdate", function(self, elapsed)
  delay = delay - elapsed
  if delay > 0 then return end
  self:Hide()
  if LootFrame:IsShown() and UpdateAll() and tries < 10 then
    tries, delay = tries + 1, 0.3
    self:Show()
  end
end)

hooksecurefunc("LootFrame_Update", Schedule)
watcher:RegisterEvent("LOOT_OPENED")
watcher:RegisterEvent("LOOT_SLOT_CHANGED")
watcher:SetScript("OnEvent", Schedule)
