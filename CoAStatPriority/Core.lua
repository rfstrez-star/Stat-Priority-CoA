local ADDON, ns = ...

local STAT_NAMES = {
  HIT = "Toucher", SPELL_HIT = "Toucher des sorts", EXPERTISE = "Expertise",
  AGILITY = "Agilité", STRENGTH = "Force", INTELLECT = "Intelligence",
  SPIRIT = "Esprit", STAMINA = "Endurance", CRIT = "Coup critique",
  HASTE = "Hâte", ARMOR_PEN = "Pénétration d'armure", SPELL_POWER = "Puissance des sorts",
  ATTACK_POWER = "Puissance d'attaque", MP5 = "Mana/5 s", DODGE = "Esquive",
  PARRY = "Parade", BLOCK = "Blocage", BLOCK_VALUE = "Valeur de blocage",
  DEFENSE = "Défense", ARMOR = "Armure", SPELL_PEN = "Pénétration des sorts",
  WEAPON_DAMAGE = "Dégâts de l'arme", DPS = "Dégâts par seconde", RESILIENCE = "Résilience",
  PVE_POWER = "Puissance JcE", PVP_POWER = "Puissance JcJ",
  FIRE_RES = "Résistance au Feu", NATURE_RES = "Résistance à la Nature",
  FROST_RES = "Résistance au Givre", SHADOW_RES = "Résistance à l'Ombre",
  ARCANE_RES = "Résistance aux Arcanes",
}
ns.STAT_NAMES = STAT_NAMES
local PRIMARY_NAMES = {
  Agility = "Agilité", Strength = "Force", Intellect = "Intelligence",
  Spirit = "Esprit", Stamina = "Endurance",
}

local function Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff33ccffCoA Stats|r : " .. msg)
end

ns.Print = Print

-- Renvoie specInfo (données du client) et priority (Data.lua, ou nil si spé inconnue).
-- Renvoie nil si aucune spé n'est active ou si l'API de CoA est absente.
function ns.GetActiveSpec()
  if not (C_CharacterAdvancement and C_CharacterAdvancement.GetActiveChrSpec
      and C_ClassInfo and C_ClassInfo.GetSpecInfoByID) then
    return nil
  end
  local specID = C_CharacterAdvancement.GetActiveChrSpec()
  local info = specID and C_ClassInfo.GetSpecInfoByID(specID)
  if not info then return nil end

  local priority = ns.Priorities[tostring(info.Class):upper() .. ":" .. tostring(info.Spec):upper()]
  if not priority then
    -- Secours : même classe, spé retrouvée par son nom affiché.
    local prefix = tostring(info.Class):upper() .. ":"
    for key, p in pairs(ns.Priorities) do
      if key:sub(1, #prefix) == prefix and p.name == info.Name then
        priority = p
        break
      end
    end
  end
  return info, priority
end

function ns.FormatRank(rank)
  local names = {}
  for i, stat in ipairs(rank) do names[i] = STAT_NAMES[stat] or stat end
  local text = table.concat(names, " / ")
  if rank.cap then text = text .. " |cff999999(jusqu'au plafond)|r" end
  return text
end

local function PrimaryText(info)
  local names = {}
  for _, stat in ipairs(info.PrimaryStats or {}) do
    if stat ~= "None" then names[#names + 1] = PRIMARY_NAMES[stat] or tostring(stat) end
  end
  return #names > 0 and table.concat(names, ", ") or "non indiquées"
end

local frame = CreateFrame("Frame", "CoAStatPriorityTooltipFrame", UIParent)
frame:SetWidth(300)
frame:SetHeight(120)
frame:SetPoint("CENTER")
frame:SetBackdrop({
  bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 16,
  insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", frame.StartMoving)
frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
frame:Hide()

local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", 2, 2)
close:SetScript("OnClick", function()
  frame:Hide()
  CoAStatPriorityDB.shown = false
end)

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 12, -12)
local body = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
body:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
body:SetWidth(276)
body:SetJustifyH("LEFT")
body:SetSpacing(3)

local function Refresh()
  local info, priority = ns.GetActiveSpec()
  if not info then
    title:SetText("Aucune spé active")
    body:SetText("Choisis une spécialisation pour voir ses priorités.")
  else
    title:SetText(ns.ClassFr(priority and priority.class or info.Class) .. " - " .. ns.SpecFr(info.Name or info.Spec))
    local lines = { "|cffffd100Stats principales (jeu) :|r " .. PrimaryText(info) }
    if priority then
      lines[#lines + 1] = "|cffffd100Priorité PvE (communauté) :|r"
      for i, rank in ipairs(priority) do
        lines[#lines + 1] = i .. ". " .. ns.FormatRank(rank)
      end
    else
      lines[#lines + 1] = "Pas de priorité connue pour " .. tostring(info.Class) .. ":" .. tostring(info.Spec)
    end
    body:SetText(table.concat(lines, "\n"))
  end
  frame:SetHeight(title:GetHeight() + body:GetHeight() + 34)
  return info
end
ns.Refresh = Refresh

-- La spé peut ne pas être disponible dès la connexion : on réessaie pendant 10 s.
local retry = CreateFrame("Frame")
retry:Hide()
local waited, tick = 0, 0
retry:SetScript("OnUpdate", function(self, elapsed)
  waited, tick = waited + elapsed, tick + elapsed
  if tick < 1 then return end
  tick = 0
  if Refresh() or waited >= 10 then self:Hide() end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ASCENSION_CA_SPECIALIZATION_ACTIVE_ID_CHANGED")
events:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 ~= ADDON then return end
    CoAStatPriorityDB = CoAStatPriorityDB or { shown = true }
    if CoAStatPriorityDB.shown then frame:Show() end
    Print("clique sur l'icône de la minicarte ou tape |cffffff00/coastats panneau|r. Autres commandes : |cffffff00/coastats|r (résumé), |cffffff00sacs|r (objets meilleurs dans tes sacs), |cffffff00alerte|r, |cffffff00bulle|r, |cffffff00minicarte|r.")
  elseif not Refresh() then
    waited, tick = 0, 0
    retry:Show()
  end
end)

SLASH_COASTATPRIORITY1 = "/coastats"
SlashCmdList["COASTATPRIORITY"] = function(msg)
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  if msg == "panneau" then return ns.TogglePanel() end
  if msg == "sacs" then return ns.ShowUpgrades() end
  if msg == "alerte" then
    CoAStatPriorityDB.alert = CoAStatPriorityDB.alert == false
    Print("alerte d'objet meilleur " .. (CoAStatPriorityDB.alert and "activée." or "désactivée."))
    return
  end
  if msg == "minicarte" then
    CoAStatPriorityDB.minimap = CoAStatPriorityDB.minimap == false
    return ns.ShowButton()
  end
  if msg == "bulle" then
    CoAStatPriorityDB.tooltip = CoAStatPriorityDB.tooltip == false
    Print("gain dans les infobulles et le butin " .. (CoAStatPriorityDB.tooltip and "activé." or "désactivé."))
    return
  end
  if frame:IsShown() then
    frame:Hide()
  else
    Refresh()
    frame:Show()
  end
  CoAStatPriorityDB.shown = frame:IsShown() and true or false
end
