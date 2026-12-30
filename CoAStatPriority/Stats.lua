-- Lecture des stats du personnage et des plafonds, avec les valeurs du client.
local _, ns = ...

-- true si la spé vit de ses coups (arme), false si elle vit de ses sorts.
function ns.IsPhysical(priority)
  local hit, spellHit, first
  for _, rank in ipairs(priority) do
    for _, stat in ipairs(rank) do
      if stat == "HIT" then hit = true elseif stat == "SPELL_HIT" then spellHit = true end
      if first == nil then
        if stat == "HIT" or stat == "STRENGTH" or stat == "AGILITY" or stat == "ATTACK_POWER" then
          first = true
        elseif stat == "INTELLECT" or stat == "SPELL_POWER" then
          first = false
        end
      end
    end
  end
  -- Sentinel : l'Intelligence passe avant tout, mais c'est bien un archer.
  return (hit and not spellHit) or first or false
end

-- Plusieurs spés de CoA n'ont pas de mana : même test que la fiche de personnage.
function ns.HasMana()
  if UnitHasMana then return UnitHasMana("player") and true or false end
  return UnitPowerType("player") == 0
end

-- "melee", "ranged" ou "caster"
function ns.GetKind(priority)
  if not ns.IsPhysical(priority) then return "caster" end
  return priority.role == "Ranged DPS" and "ranged" or "melee"
end

-- Bonus de toucher venant des talents et effets, tenu à jour par le client.
local function DynamicBonus(group)
  local id = Enum and Enum.StatQueryGroup and Enum.StatQueryGroup[group]
  return id and CR_DYNAMIC_STATS and tonumber(CR_DYNAMIC_STATS[id]) or 0
end

-- Plafond face à un boss : { indice de score, valeur visée en %, bonus hors score }.
-- HIT_CAP_* dépend des règles du royaume, d'où l'usage des constantes du client.
function ns.GetCap(stat, kind)
  if stat == "SPELL_HIT" then
    return { 8, HIT_CAP_SPELLS or 17, DynamicBonus("SpellHit") }
  elseif stat == "HIT" then
    if kind == "ranged" then return { 7, HIT_CAP_RANGED or 8, DynamicBonus("RangedHit") } end
    return { 6, HIT_CAP_MELEE or 8, DynamicBonus("MeleeHit") }
  elseif stat == "EXPERTISE" then
    return { 24, 6.5, 0 }
  end
end

local function Percent(v) return (("%.1f"):format(v):gsub("%.", ",")) .. " %" end
local function Whole(v) return tostring(math.floor(v + 0.5)) end
ns.Percent = Percent

local function BestSchool(fn)
  local best = 0
  for school = 2, 7 do best = math.max(best, fn(school) or 0) end
  return best
end

local function Expertise()
  if GetExpertisePercent then return (GetExpertisePercent()) end
  return GetExpertise() * 0.25
end

local CRIT = { caster = function() return BestSchool(GetSpellCritChance) end,
  ranged = function() return GetRangedCritChance() end, melee = function() return GetCritChance() end }
local HASTE = { melee = 18, ranged = 19, caster = 20 }
local HIT_INDEX = { HIT = true, SPELL_HIT = true }

local function UnitStatValue(index)
  return function() return Whole((select(2, UnitStat("player", index)))) end
end

local READERS = {
  STRENGTH = UnitStatValue(1), AGILITY = UnitStatValue(2), STAMINA = UnitStatValue(3),
  INTELLECT = UnitStatValue(4), SPIRIT = UnitStatValue(5),
  ATTACK_POWER = function(kind)
    local base, plus, minus = (kind == "ranged" and UnitRangedAttackPower or UnitAttackPower)("player")
    return Whole(base + plus + minus)
  end,
  SPELL_POWER = function(_, priority)
    if priority and (priority.role == "Healer" or priority.name == "Fleshweaver") then
      return Whole(GetSpellBonusHealing())
    end
    return Whole(BestSchool(GetSpellBonusDamage))
  end,
  CRIT = function(kind) return Percent(CRIT[kind]()) end,
  HASTE = function(kind) return Percent(GetCombatRatingBonus(HASTE[kind])) end,
  ARMOR_PEN = function() return Percent(GetArmorPenetration()) end,
  SPELL_PEN = function() return Whole(GetSpellPenetration()) end,
  MP5 = function() return Whole(GetManaRegen() * 5) end,
  DODGE = function() return Percent(GetDodgeChance()) end,
  PARRY = function() return Percent(GetParryChance()) end,
  BLOCK = function() return Percent(GetBlockChance()) end,
  BLOCK_VALUE = function() return Whole(GetShieldBlock()) end,
  ARMOR = function() return Whole((select(2, UnitArmor("player")))) end,
  WEAPON_DAMAGE = function()
    local low, high = UnitDamage("player")
    return Whole(low) .. " - " .. Whole(high)
  end,
  RESILIENCE = function() return Whole(GetCombatRating(15)) end,
  PVE_POWER = function() return Whole(UnitPvEPower("player")) end,
  PVP_POWER = function() return Whole(UnitPvPPower("player")) end,
}

-- Avancement vers un plafond : actuel, visé, score manquant (nil si incalculable), texte.
function ns.GetProgress(stat, kind)
  if stat == "DEFENSE" then
    -- 5,6 % de critiques en moins, à 0,04 % par point au-dessus de 5 x niveau.
    local base, bonus = UnitDefense("player")
    local current, target = base + bonus, UnitLevel("player") * 5 + 140
    return current, target, nil, Whole(current) .. " / " .. Whole(target)
  end
  local cap = ns.GetCap(stat, kind)
  if not cap then return nil end
  local rating, bonus = GetCombatRating(cap[1]) or 0, GetCombatRatingBonus(cap[1]) or 0
  local current = HIT_INDEX[stat] and bonus + cap[3] or Expertise()
  local missing
  if rating > 0 and bonus > 0 and current < cap[2] then
    local perPoint = (stat == "EXPERTISE" and bonus * 0.25 or bonus) / rating
    missing = math.ceil((cap[2] - current) / perPoint)
  end
  return current, cap[2], missing, Percent(current) .. " / " .. Percent(cap[2])
end

-- Valeur affichable d'une stat, "?" si le client ne la fournit pas.
function ns.GetValue(stat, kind, priority)
  local ok, text
  if stat == "HIT" or stat == "SPELL_HIT" or stat == "EXPERTISE" or stat == "DEFENSE" then
    ok, text = pcall(function() return (select(4, ns.GetProgress(stat, kind))) end)
  elseif READERS[stat] then
    ok, text = pcall(READERS[stat], kind, priority)
  end
  return ok and text or "?"
end
