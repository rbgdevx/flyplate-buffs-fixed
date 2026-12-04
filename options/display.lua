local _, fPB = ...

local ipairs = ipairs
local pairs = pairs
local GenerateClosure = GenerateClosure
local InCombatLockdown = InCombatLockdown

local Client = fPB.Client
local Controls = fPB.Controls
local Defaults = fPB.Defaults
local L = fPB.L
local Options = fPB.Options
local Settings = fPB.Settings
local DurationSlider = fPB.DurationSlider

local DisplayOptions = {}
fPB.DisplayOptions = DisplayOptions

local modes = { L["All + spell styles"], L["Mine + spell list"], L["Spell list only"], L["Mine only"], L["None"] }
local categories = {
  { "defensive", "Big defensives", true },
  { "important", "Important auras", true },
  { "external", "External defensives", true },
  { "crowdControl", "Crowd control", false },
  { "dispellable", "Dispellable" },
  { "stealable", "Stealable buffs", true },
}
local dispelTypes = Client.forever and { "Magic", "Curse", "Disease", "Poison" }
  or { "Magic", "Curse", "Disease", "Poison", "Enrage", "Bleed" }

local function getBroad(key)
  local settings = fPB.db.profile[key]
  return settings and settings.mode or "inherit"
end

local function setBroad(key, _, value)
  local profile = fPB.db.profile
  profile[key] = profile[key] or { categories = {} }
  profile[key].mode = value
  Options:Changed()
end

local function getCategory(key, category)
  local settings = fPB.db.profile[key]
  return settings and settings.categories[category] or false
end

local function setCategory(key, category, _, value)
  local profile = fPB.db.profile
  profile[key] = profile[key] or { mode = "inherit", categories = {} }
  profile[key].categories[category] = value
  Options:Changed()
end

local function categoryDisabled(key)
  local settings = fPB.db.profile[key]
  return InCombatLockdown() or not settings or settings.mode ~= "categories"
end

local function getDispelType(key, kind)
  local settings = fPB.db.profile[key]
  if kind == "all" then
    return settings and settings.all ~= false
  end
  return settings and settings[kind] == true
end

local function setDispelType(key, kind, _, value)
  local profile = fPB.db.profile
  profile[key] = profile[key] or { all = true }
  profile[key][kind] = value
  Options:Changed()
end

local function dispelTypeDisabled(key)
  return InCombatLockdown() or getDispelType(key, "all")
end

local function dispelType(key, kind, order)
  local label = kind == "all" and "All" or kind == "noDispelType" and "No dispel type" or kind
  local tooltip = kind == "noDispelType" and "Includes auras without a dispel type, like Sprint." or nil
  local toggle = Controls:Toggle(label, order, tooltip)
  toggle.get = GenerateClosure(getDispelType, key, kind)
  toggle.set = GenerateClosure(setDispelType, key, kind)
  if kind ~= "all" then
    toggle.disabled = GenerateClosure(dispelTypeDisabled, key)
  end
  return toggle
end

local function addDispelTypeControls(args, key, order, spellRules)
  args.dispelTypes = Controls:Description("Dispel types", order)
  if spellRules then
    args.dispelTypesNote =
      Controls:Description("Spells on your list bypass this filter unless opted-in (per spell).", order + 0.1)
  end
  args.dispelTypeAll = dispelType(key, "all", order + 1)
  for index, kind in ipairs(dispelTypes) do
    args["dispelType" .. kind] = dispelType(key, kind, order + index + 1)
  end
  args.dispelTypeNo = dispelType(key, "noDispelType", order + #dispelTypes + 2)
end

local function limitDisabled(prefix)
  return InCombatLockdown() or fPB.db.profile[prefix .. "Unlimited"]
end

local function confirmUnlimited(_, value)
  return value
end

local function unlimitedToggle()
  local toggle = Controls:Toggle("Unlimited icons", 4)
  toggle.confirm = confirmUnlimited
  toggle.confirmText = L["Unlimited icons may impact performance."]
  return toggle
end

local function groupLimit(prefix)
  local limit = Controls:Range("Maximum icons per group", 3, 1, 10)
  limit.desc = L["Each group can display this many icons. Multiple groups can show more icons above one nameplate."]
  limit.disabled = GenerateClosure(limitDisabled, prefix)
  return limit
end

local function limitControls(key, show, prefix)
  local args = {
    [key] = show,
    [prefix .. "Limit"] = groupLimit(prefix),
    [prefix .. "Unlimited"] = unlimitedToggle(),
  }
  for _, control in pairs(args) do
    control.width = "relative"
    control.relWidth = 1 / 3
  end
  return Controls:Group("", 2, args)
end

local function durationLimitDisabled(prefix)
  return InCombatLockdown() or fPB.db.profile[prefix .. "NoDurationLimit"]
end

local function setDuration(prefix, friendly, helpful, info, value)
  local profile, key = fPB.db.profile, info[#info]
  if profile[key] ~= value then
    profile[key] = value
    Settings:ApplyDurationLimit(prefix, friendly, helpful)
    Options:RefreshDurationControls(info)
  end
end

local function durationControls(prefix, friendly, helpful)
  local label = helpful and "Maximum buff duration (seconds)" or "Maximum debuff duration (seconds)"
  local duration = Controls:Range(label, 1, 1, 120)
  duration.desc = L["Uses the full duration, not the time left. Permanent auras are hidden while a limit is set."]
  duration.disabled = GenerateClosure(durationLimitDisabled, prefix)
  duration.dialogControl = DurationSlider.widgetType
  local set = GenerateClosure(setDuration, prefix, friendly, helpful)
  duration.set = set

  local noLimit = Controls:Toggle("No duration limit", 2)
  noLimit.set = set
  duration.width, duration.relWidth = "relative", 1 / 3
  noLimit.width, noLimit.relWidth = "relative", 1 / 3
  return Controls:Group("", 2.5, {
    [prefix .. "MaxDuration"] = duration,
    [prefix .. "NoDurationLimit"] = noLimit,
  })
end

local function broadMode(key, helpful)
  local mode = Controls:Select("Show", 2, {
    inherit = L[helpful and "Use friendly buffs setting" or "Use enemy debuffs setting"],
    all = L["All"],
    mine = L["Only mine"],
    categories = L["Selected categories"],
    none = L["None"],
  })
  mode.width = "double"
  mode.get = GenerateClosure(getBroad, key)
  mode.set = GenerateClosure(setBroad, key)
  return mode
end

local function broadCategory(key, category, order)
  local toggle = Controls:Toggle(category[2], order)
  toggle.get = GenerateClosure(getCategory, key, category[1])
  toggle.set = GenerateClosure(setCategory, key, category[1])
  toggle.disabled = GenerateClosure(categoryDisabled, key)
  return toggle
end

local function broadSection(key, title, order, helpful, prefix)
  local args = {
    note = Controls:Description("Blizzard supports categories here, not individual spell rules.", 1),
    show = limitControls("mode", broadMode(key, helpful), prefix),
    duration = durationControls(prefix, not helpful, helpful),
    categoriesNote = Controls:Description(
      'Set Show to "Selected categories", then check the categories you want to see.',
      3
    ),
  }
  local categoryOrder = 4
  for _, category in ipairs(categories) do
    if category[3] == nil or category[3] == helpful then
      args[category[1]] = broadCategory(key, category, categoryOrder)
      categoryOrder = categoryOrder + 1
    end
  end
  addDispelTypeControls(args, prefix .. "DispelTypes", categoryOrder, false)
  return {
    type = "group",
    name = L[title],
    inline = true,
    order = order,
    args = args,
  }
end

local function getSpellCategory(key, category)
  return fPB.db.profile[key][category]
end

local function setSpellCategory(key, category, _, value)
  fPB.db.profile[key][category] = value
  Options:Changed()
end

local function spellCategory(key, category, order)
  local toggle = Controls:Toggle(category[2], order)
  toggle.get = GenerateClosure(getSpellCategory, key, category[1])
  toggle.set = GenerateClosure(setSpellCategory, key, category[1])
  return toggle
end

local function spellSection(key, title, order, prefix)
  local show = Controls:Select("Show", 2, modes)
  show.width = "double"
  local helpful = key == "showBuffs"
  local categoryKey = helpful and "friendlyBuffCategories" or "enemyDebuffCategories"
  local args = {
    note = Controls:Description("Choose a starting set, then customize individual spells in Spells.", 1),
    show = limitControls(key, show, prefix),
    duration = durationControls(prefix, helpful, helpful),
    categoriesNote = Controls:Description(
      "Uncheck a category to hide matching auras that aren't in your spell list.",
      3
    ),
  }
  local categoryOrder = 4
  for index, category in ipairs(categories) do
    if Defaults.profile[categoryKey][category[1]] ~= nil then
      args[category[1]] = spellCategory(categoryKey, category, categoryOrder)
      categoryOrder = categoryOrder + 1
    end
  end
  addDispelTypeControls(args, prefix .. "DispelTypes", categoryOrder, true)
  return {
    type = "group",
    name = L[title],
    inline = true,
    order = order,
    args = args,
  }
end

function DisplayOptions:Build()
  local visibility = {
    targetOnly = Controls:Toggle("Target only", 1),
  }
  local general = {
    settings = Controls:Row(1, {
      hidePermanent = Controls:Toggle("Hide unlisted permanent auras", 1),
      showTooltip = Controls:Toggle("Show tooltip", 2),
      tooltipInCombat = Controls:Toggle("Allow tooltips in combat", 3),
    }),
  }
  general.settings.args.tooltipInCombat.disabled = function()
    return not fPB.db.profile.showTooltip
  end
  local args = {
    general = Controls:Group("General", 5, general),
    units = Controls:Group("Which nameplates?", 20, {
      relation = Controls:Row(1, {
        showOnEnemy = Controls:Toggle("Show on enemies", 1),
        showOnFriend = Controls:Toggle("Show on allies", 2),
        showOnNeutral = Controls:Toggle("Show on neutral units", 3),
      }),
      types = Controls:Row(2, {
        showOnPlayers = Controls:Toggle("Show on players", 1),
        showOnPets = Controls:Toggle("Show on pets", 2),
        showOnNPC = Controls:Toggle("Show on NPCs", 3),
      }),
    }),
    combat = Controls:Group("Combat", 30, {
      settings = Controls:Row(1, {
        showOnlyInCombat = Controls:Toggle("Show only in combat", 1),
        showUnitInCombat = Controls:Toggle("Show only on units in combat", 2),
      }),
    }),
  }
  if Client.modern then
    args.enemyDebuffs = spellSection("showDebuffs", "Enemy debuffs", 1, "enemyDebuff")
    args.enemyBuffs = broadSection("modernEnemyBuffs", "Enemy buffs", 2, true, "enemyBuff")
    args.friendlyDebuffs = broadSection("modernFriendlyDebuffs", "Friendly debuffs", 3, false, "friendlyDebuff")
    args.friendlyBuffs = spellSection("showBuffs", "Friendly buffs", 4, "friendlyBuff")
  else
    args.debuffsRow = Controls:Row(1, { showDebuffs = Controls:Select("Show debuffs", 1, modes) })
    args.buffsRow = Controls:Row(2, { showBuffs = Controls:Select("Show buffs", 1, modes) })
    visibility.notHideOnPersonalResource = Controls:Toggle("Don't hide buffs on personal resource bar", 2)
  end
  general.visibility = Controls:Row(2, visibility)
  return { type = "group", name = L["Display"], order = 1, args = args }
end
