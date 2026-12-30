-- Panneau complet (stats du personnage + priorités expliquées) et bouton de minicarte.
local ADDON, ns = ...

local WIDTH, MARGIN = 470, 14
local INNER = WIDTH - 2 * MARGIN
local ICON = "Interface\\AddOns\\" .. ADDON .. "\\Media\\stats"
local GOLD, GREY, GREEN, RED = "|cffffd100", "|cff999999", "|cff33ff33", "|cffff6b6b"

-- POURQUOI CETTE STAT -----------------------------------------------------------
local WHY = {
  HIT = "Tes coups ratent moins. Ne sert plus à rien au-delà du plafond.",
  SPELL_HIT = "Tes sorts ratent moins. Ne sert plus à rien au-delà du plafond.",
  EXPERTISE = "Tes attaques sont moins esquivées et parées, jusqu'au plafond.",
  AGILITY = "Augmente ton critique et ton esquive, et souvent ta puissance d'attaque.",
  STRENGTH = "Augmente ta puissance d'attaque, donc tes coups.",
  INTELLECT = { mana = "Augmente ton mana et ton critique des sorts, et souvent tes dégâts.",
    other = "Augmente ton critique des sorts, et souvent tes dégâts." },
  SPIRIT = { mana = "Régénère vie et mana. Certaines spés en tirent aussi dégâts ou soins.",
    other = "Régénère ta vie hors combat. Certaines spés en tirent aussi dégâts ou soins." },
  STAMINA = "Augmente tes points de vie.",
  CRIT = { caster = "Plus de sorts critiques.", other = "Plus de coups critiques." },
  HASTE = { caster = "Tes sorts partent plus vite.", other = "Tu frappes plus vite." },
  ARMOR_PEN = "Tes coups physiques ignorent une partie de l'armure.",
  SPELL_POWER = { healer = "Augmente directement tes soins.", other = "Augmente directement tes sorts." },
  ATTACK_POWER = "Augmente directement les dégâts de tes attaques.",
  MP5 = "Rend du mana régulièrement, même en combat.",
  DODGE = "Évite complètement certaines attaques.",
  PARRY = "Évite complètement certaines attaques de face.",
  BLOCK = "Bloque plus souvent avec ton bouclier.",
  BLOCK_VALUE = "Chaque blocage arrête plus de dégâts.",
  DEFENSE = "Au plafond, les boss ne peuvent plus te porter de coups critiques.",
  ARMOR = "Réduit les dégâts physiques reçus.",
  SPELL_PEN = "Réduit les résistances magiques de ta cible.",
  WEAPON_DAMAGE = "Une meilleure arme augmente tous tes coups.",
}

local function Why(stat, kind, priority)
  local why = WHY[stat]
  if type(why) == "table" then
    why = (ns.HasMana() and why.mana) or (priority.role == "Healer" and why.healer) or (kind == "caster" and why.caster)
      or why.other or why.caster
  end
  return why or ""
end

-- CONSEIL DU MOMENT ---------------------------------------------------------------
-- Sans mana, la stat « Mana/5 s » ne sert à rien : on ne la montre pas.
local function Shown(stat) return stat ~= "MP5" or ns.HasMana() end

local function RankNames(rank)
  local names = {}
  for _, stat in ipairs(rank) do
    if Shown(stat) then names[#names + 1] = ns.STAT_NAMES[stat] or stat end
  end
  return table.concat(names, " / ")
end

-- Premier plafond non atteint, puis les deux premières stats sans plafond.
function ns.GetNextStep(priority, kind)
  local free = {}
  for _, rank in ipairs(priority) do
    if not rank.cap then free[#free + 1] = RankNames(rank) end
  end
  local aim = (free[1] or "?") .. (free[2] and ", puis " .. free[2] or "")

  local max = GetMaxLevel and GetMaxLevel() or 60
  if UnitLevel("player") < max then
    return "Tu montes encore en niveau : les plafonds visent les boss, ils peuvent attendre. Mise sur " .. aim .. "."
  end
  for _, rank in ipairs(priority) do
    if rank.cap then
      for _, stat in ipairs(rank) do
        local ok, current, target, missing, text = pcall(ns.GetProgress, stat, kind)
        if ok and current and current < target then
          -- Pas « d'abord » : quelques points de toucher ne compensent pas toute perte ailleurs.
          return ("%s sous le plafond de boss : %s%s. À gain proche, prends la pièce qui en donne. Sinon, mise sur %s."):format(ns.STAT_NAMES[stat], text,
            missing and (" (il manque environ " .. missing .. " de score)") or "", aim)
        end
      end
    end
  end
  return "Mise sur " .. aim .. "."
end

-- FENÊTRE ---------------------------------------------------------------------------
local panel
local OTHERS = { "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT", "ATTACK_POWER", "SPELL_POWER",
  "CRIT", "HASTE", "HIT", "SPELL_HIT", "EXPERTISE", "ARMOR_PEN", "SPELL_PEN", "MP5", "ARMOR", "DEFENSE", "DODGE", "PARRY",
  "BLOCK", "BLOCK_VALUE", "RESILIENCE", "PVE_POWER", "PVP_POWER" }

local function Text(font, width, justify)
  local fs = panel:CreateFontString(nil, "OVERLAY", font)
  if width then fs:SetWidth(width) end
  fs:SetJustifyH(justify or "LEFT")
  return fs
end

-- "Tooltip" dans le nom des cadres : CoA Translate ignore ces cadres. Sinon il
-- prend nos textes français pour de l'anglais ("Endurance" -> "Endurcissement").
local function Build()
  panel = CreateFrame("Frame", "CoAStatPriorityTooltipPanel", UIParent)
  panel:SetWidth(WIDTH)
  panel:SetHeight(400)
  panel:SetPoint("CENTER")
  panel:SetFrameStrata("HIGH")
  panel:SetToplevel(true)
  panel:SetClampedToScreen(true)
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
  tinsert(UISpecialFrames, "CoAStatPriorityTooltipPanel")   -- Échap ferme le panneau
  local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")

  if StrezStyle then
    StrezStyle.Fond(panel)
    StrezStyle.Entete(panel, 34)
    StrezStyle.Croix(close)
    close:SetPoint("TOPRIGHT", -6, -6)
  else
    panel:SetBackdrop({
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    close:SetPoint("TOPRIGHT", 0, 0)
  end

  local icon = panel:CreateTexture(nil, "OVERLAY")
  icon:SetTexture(ICON)
  icon:SetWidth(26)
  icon:SetHeight(26)
  icon:SetPoint("TOPLEFT", 8, -5)
  panel.title = Text("GameFontNormalLarge")
  panel.title:SetPoint("LEFT", icon, "RIGHT", 8, 0)

  panel.advice = Text("GameFontHighlight", INNER)
  panel.advice:SetSpacing(2)
  panel.nextStep = Text("GameFontHighlight", INNER)
  panel.nextStep:SetSpacing(2)
  panel.rankHeader = Text("GameFontNormal", INNER)
  panel.otherHeader = Text("GameFontNormal", INNER)
  panel.footer = Text("GameFontDisableSmall", INNER)
  panel.rows, panel.others = {}, {}
end

local function Row(i)
  local row = panel.rows[i]
  if not row then
    row = { name = Text("GameFontHighlight", INNER - 195), value = Text("GameFontHighlight", 190, "RIGHT"),
      why = Text("GameFontDisableSmall", INNER - 20) }
    panel.rows[i] = row
  end
  return row
end

local function Other(i)
  local cell = panel.others[i]
  if not cell then
    cell = { name = Text("GameFontHighlightSmall", 140), value = Text("GameFontHighlightSmall", 70, "RIGHT") }
    panel.others[i] = cell
  end
  return cell
end

-- Place un texte sous le précédent et renvoie la nouvelle hauteur utilisée.
local function Put(fs, x, y, gap)
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -y)
  fs:Show()
  local height = fs:GetStringHeight()
  if not height or height == 0 then height = fs:GetHeight() end
  return y + height + (gap or 0)
end

local function HideFrom(list, first)
  for i = first, #list do
    for _, fs in pairs(list[i]) do fs:Hide() end
  end
end

local function ClassName(priority)
  local fr = CoAFR and CoAFR.reglages and CoAFR.reglages.actif and CoAFR.langue == "frFR" and CoAFR.ClassesFr
  return fr and fr[priority.class] or priority.class
end

local function Update()
  local info, priority = ns.GetActiveSpec()
  if not priority then
    panel.title:SetText("Stats et priorités")
    panel.advice:SetText(info and "Je n'ai pas de priorité pour cette spé."
      or "Choisis une spécialisation pour voir ses priorités.")
    local y = Put(panel.advice, MARGIN, 46, MARGIN)
    for _, fs in ipairs({ panel.nextStep, panel.rankHeader, panel.otherHeader, panel.footer }) do fs:Hide() end
    HideFrom(panel.rows, 1)
    HideFrom(panel.others, 1)
    panel:SetHeight(y)
    return
  end

  local kind = ns.GetKind(priority)
  panel.title:SetText(ClassName(priority) .. " - " .. (info.Name or priority.name)
    .. GREY .. "  niveau " .. UnitLevel("player") .. "|r")
  panel.advice:SetText(ns.Advice[priority.class .. ":" .. priority.name] or "")
  local y = Put(panel.advice, MARGIN, 46, 8)
  panel.nextStep:SetText(GREEN .. "À faire maintenant :|r " .. ns.GetNextStep(priority, kind))
  y = Put(panel.nextStep, MARGIN, y, 12)

  panel.rankHeader:SetText("Tes priorités, dans l'ordre (PvE)")
  y = Put(panel.rankHeader, MARGIN, y, 5)
  local listed = {}
  for i, rank in ipairs(priority) do
    local row, values, whys = Row(i), {}, {}
    for _, stat in ipairs(rank) do
      listed[stat] = true
      if Shown(stat) then
        local text = ns.GetValue(stat, kind, priority)
        if rank.cap then
          local ok, current, target = pcall(ns.GetProgress, stat, kind)
          if ok and current then text = (current >= target and GREEN or RED) .. text .. "|r" end
        end
        values[#values + 1] = text
        local why = Why(stat, kind, priority)
        if why ~= whys[#whys] then whys[#whys + 1] = why end
      end
    end
    row.name:SetText(GOLD .. i .. ".|r " .. RankNames(rank))
    row.value:SetText(table.concat(values, "  ||  "))
    row.why:SetText(table.concat(whys, " "))
    Put(row.value, WIDTH - MARGIN - 190, y)
    y = Put(row.name, MARGIN, y, 1)
    y = Put(row.why, MARGIN + 16, y, 5)
  end
  HideFrom(panel.rows, #priority + 1)

  -- Une seule ligne de toucher : celle qui correspond à la spé.
  if listed.HIT or listed.SPELL_HIT then listed.HIT, listed.SPELL_HIT = true, true
  elseif kind == "caster" then listed.HIT = true
  else listed.SPELL_HIT = true end
  panel.otherHeader:SetText("Tes autres stats")
  y = Put(panel.otherHeader, MARGIN, y + 5, 5)
  local n, height = 0, 0
  for _, stat in ipairs(OTHERS) do
    local value = not listed[stat] and Shown(stat) and ns.GetValue(stat, kind, priority)
    if value and value ~= "?" then
      n = n + 1
      local cell, right = Other(n), n % 2 == 0
      local x = right and MARGIN + INNER / 2 + 6 or MARGIN
      -- Hors priorité, le plafond n'intéresse pas : on ne montre que la valeur.
      cell.name:SetText(GREY .. (ns.STAT_NAMES[stat] or stat) .. "|r")
      cell.value:SetText((value:gsub(" / .*", "")))
      Put(cell.value, x + 142, y)
      height = Put(cell.name, x, y, 3)
      if right then y = height end
    end
  end
  if n % 2 == 1 then y = height end
  HideFrom(panel.others, n + 1)

  panel.footer:SetText("Ordre de la communauté (juillet 2026), à adapter. Plafonds : boss de raid.")
  y = Put(panel.footer, MARGIN, y + 7, MARGIN)
  panel:SetHeight(y)
end

-- Mise à jour groupée : au plus une fois tous les 0,3 s quand une stat change.
local function StartUpdates()
  local dirty, elapsedTotal = false, 0
  for _, event in ipairs({ "UNIT_STATS", "UNIT_AURA", "UNIT_INVENTORY_CHANGED", "UNIT_ATTACK_POWER",
      "UNIT_RANGED_ATTACK_POWER", "UNIT_DEFENSE", "UNIT_RESISTANCES", "COMBAT_RATING_UPDATE", "PLAYER_DAMAGE_DONE_MODS",
      "PLAYER_LEVEL_UP", "ASCENSION_CA_SPECIALIZATION_ACTIVE_ID_CHANGED" }) do
    panel:RegisterEvent(event)
  end
  panel:SetScript("OnEvent", function(_, event, unit)
    if event:sub(1, 5) ~= "UNIT_" or unit == "player" then dirty = true end
  end)
  panel:SetScript("OnUpdate", function(_, elapsed)
    elapsedTotal = elapsedTotal + elapsed
    if elapsedTotal < 0.3 then return end
    elapsedTotal = 0
    if dirty then
      dirty = false
      Update()
    end
  end)
  panel:SetScript("OnShow", Update)
end

function ns.TogglePanel()
  if not panel then
    Build()
    StartUpdates()
    Update()
    return
  end
  if panel:IsShown() then panel:Hide() else panel:Show() end
end

-- BOUTON DE MINICARTE -----------------------------------------------------------------
local button

local function Place()
  local angle = math.rad(CoAStatPriorityDB.angle or 205)
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(angle), 80 * math.sin(angle))
end

local function Drag()
  local x, y = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale()
  local cx, cy = Minimap:GetCenter()
  CoAStatPriorityDB.angle = math.deg(math.atan2(y / scale - cy, x / scale - cx))
  Place()
end

local function CreateButton()
  button = CreateFrame("Button", "CoAStatPriorityMinimapTooltipButton", Minimap)
  button:SetWidth(31)
  button:SetHeight(31)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(8)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local icon = button:CreateTexture(nil, "BACKGROUND")
  icon:SetTexture(ICON)
  icon:SetWidth(28)
  icon:SetHeight(28)
  icon:SetPoint("CENTER")
  button.icon = icon
  button:SetScript("OnClick", function(_, click)
    if IsShiftKeyDown() then ns.ShowUpgrades()
    elseif click == "RightButton" then SlashCmdList["COASTATPRIORITY"]("") else ns.TogglePanel() end
  end)
  button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", Drag) end)
  button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("CoA Stats")
    GameTooltip:AddLine("Clic gauche : stats et priorités", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Clic droit : petit résumé", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("MAJ + clic : objets meilleurs dans tes sacs", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Glisser : déplacer le bouton", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function ns.ShowButton()
  if CoAStatPriorityDB.minimap == false then
    if button then button:Hide() end
    return
  end
  if not button then CreateButton() end
  Place()
  button:Show()
end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", ns.ShowButton)
