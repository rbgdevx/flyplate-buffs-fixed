local _, fPB = ...

local ipairs = ipairs
local pairs = pairs
local tostring = tostring
local GenerateClosure = GenerateClosure
local mhuge = math.huge
local ssub = string.sub
local tconcat = table.concat
local tkeys = table.keys
local tsort = table.sort

local Appearance = fPB.Appearance
local Client = fPB.Client
local SpellRules = fPB.SpellRules

local ModernRules = {}
fPB.ModernRules = ModernRules

local categories = {
  { key = "defensive", name = "Big defensives", filter = "BIG_DEFENSIVE", helpful = true },
  { key = "important", name = "Important auras", filter = "IMPORTANT", helpful = true },
  { key = "external", name = "External defensives", filter = "EXTERNAL_DEFENSIVE", helpful = true },
  { key = "crowdControl", name = "Crowd control", filter = "CROWD_CONTROL", harmful = true },
  { key = "dispellable", name = "Dispellable", filter = "DISPELLABLE", helpful = true, harmful = true },
  { key = "stealable", name = "Stealable buffs", candidate = "isStealable", helpful = true },
}
local visibleDispelTypes = Client.forever and { Magic = true, Curse = true, Disease = true, Poison = true }
  or { Magic = true, Curse = true, Disease = true, Poison = true, Enrage = true, Bleed = true }
local namedDispelTypes = Client.forever and { "Magic", "Curse", "Disease", "Poison" }
  or {
    "Magic",
    "Curse",
    "Disease",
    "Poison",
    "Stealth",
    "Invisibility",
    "All(M+C+D+P)",
    "Special - npc only",
    "Enrage",
    "ZG Trinkets",
    "Bleed",
  }

local function copy(source)
  local result = {}
  for key, value in pairs(source) do
    result[key] = value
  end
  return result
end

local function durationForGroup(group, limit, hidePermanent)
  return limit or (hidePermanent and not group.exact and mhuge or nil)
end

local function append(groups, profile, filter, candidates, rule, mine, exact, category)
  local group = {
    filter = filter .. (mine and "|PLAYER" or "|!PLAYER"),
    candidates = candidates,
    style = Appearance:Spell(profile, rule, mine, category),
    mine = mine,
    exact = exact,
    order = #groups + 1,
  }
  groups[#groups + 1] = group
  return group
end

local function split(groups, profile, filter, candidates, onlyMine, category)
  for _, mine in ipairs(onlyMine and { true } or { true, false }) do
    append(groups, profile, filter, copy(candidates), nil, mine, false, category)
  end
end

local function applyDispelFilter(candidates, settings)
  if settings.all ~= false then
    return candidates
  end
  if settings.noDispelType then
    local excluded = {}
    for _, kind in ipairs(namedDispelTypes) do
      if not (visibleDispelTypes[kind] and settings[kind]) then
        excluded[kind] = true
      end
    end
    candidates.excludeDispelTypes = excluded
  else
    local included = {}
    for kind in pairs(visibleDispelTypes) do
      if settings[kind] then
        included[kind] = true
      end
    end
    candidates.includeDispelTypes = included
  end
  return candidates
end

local function dispelCandidates(profile, category)
  return applyDispelFilter({}, profile[category .. "DispelTypes"])
end

local function dispelFilterActive(profile, category)
  return profile[category .. "DispelTypes"].all == false
end

function ModernRules:MatchesDispelType(profile, category, dispelName, known)
  local settings = profile[category .. "DispelTypes"]
  if not known or settings.all ~= false then
    return true
  end
  if not dispelName then
    return settings.noDispelType == true
  end
  return visibleDispelTypes[dispelName] and settings[dispelName] == true
end

local function unlistedFilter(profile, friendly, filter)
  local categorySettings = profile[friendly and "friendlyBuffCategories" or "enemyDebuffCategories"]
  for _, category in ipairs(categories) do
    if categorySettings and categorySettings[category.key] == false and category.filter then
      filter = filter .. "|!" .. category.filter
    end
  end
  return filter
end

local function addExact(groups, profile, friendly)
  local mode = friendly and profile.showBuffs or profile.showDebuffs
  if mode == 5 then
    return
  end
  local filter = friendly and "HELPFUL" or "HARMFUL"
  local category = friendly and "friendlyBuff" or "enemyDebuff"
  local exclusions, styles = {}, {}
  local spells = SpellRules:Exact()
  local ids = tkeys(spells)
  tsort(ids)
  for _, id in ipairs(ids) do
    local rule = spells[id]
    exclusions[id] = true
    local show = rule.show
    if show == 1 or show == 2 or show == 4 and friendly or show == 5 and not friendly then
      for _, mine in ipairs((mode == 4 or show == 2) and { true } or { true, false }) do
        local style = Appearance:Spell(profile, rule, mine, category)
        local filtered = rule.respectDispelTypeFilter == true and dispelFilterActive(profile, category)
        local key =
          tconcat({ style.scale, style.durationSize, style.stackSize, tostring(mine), tostring(filtered) }, ":")
        local group = styles[key]
        if not group then
          local candidates = { includeSpellIDs = {} }
          if filtered then
            applyDispelFilter(candidates, profile[category .. "DispelTypes"])
          end
          group = append(groups, profile, filter, candidates, rule, mine, true, category)
          styles[key] = group
        end
        group.candidates.includeSpellIDs[id] = true
      end
    end
  end
  if mode == 1 or mode == 2 or mode == 4 then
    local candidates = dispelCandidates(profile, category)
    candidates.excludeSpellIDs = exclusions
    split(groups, profile, unlistedFilter(profile, friendly, filter), candidates, mode ~= 1, category)
  end
end

local function addBroad(groups, profile, friendly)
  local mode = friendly and profile.showDebuffs or profile.showBuffs
  local broad = profile[friendly and "modernFriendlyDebuffs" or "modernEnemyBuffs"]
  local filter = friendly and "HARMFUL" or "HELPFUL"
  local category = friendly and "friendlyDebuff" or "enemyBuff"
  local choice = broad and broad.mode or "inherit"
  if choice == "all" or choice == "mine" then
    split(groups, profile, filter, dispelCandidates(profile, category), choice == "mine", category)
  elseif choice == "inherit" then
    if mode == 1 or mode == 2 or mode == 4 then
      split(groups, profile, filter, dispelCandidates(profile, category), mode ~= 1, category)
    end
  elseif choice == "categories" then
    local excluded, excludedCandidates = "", {}
    for _, categoryDefinition in ipairs(categories) do
      if categoryDefinition[friendly and "harmful" or "helpful"] and broad.categories[categoryDefinition.key] then
        local candidates = copy(excludedCandidates)
        applyDispelFilter(candidates, profile[category .. "DispelTypes"])
        local categoryFilter = filter .. excluded
        if categoryDefinition.filter then
          categoryFilter = categoryFilter .. "|" .. categoryDefinition.filter
          excluded = excluded .. "|!" .. categoryDefinition.filter
        else
          candidates[categoryDefinition.candidate] = true
          excludedCandidates[categoryDefinition.candidate] = false
        end
        split(groups, profile, categoryFilter, candidates, false, category)
      end
    end
  end
end

local function limitGroups(groups, profile, friendly)
  local prefix = friendly and "friendly" or "enemy"
  local buffLimit = profile[prefix .. "BuffUnlimited"] and mhuge or profile[prefix .. "BuffLimit"]
  local debuffLimit = profile[prefix .. "DebuffUnlimited"] and mhuge or profile[prefix .. "DebuffLimit"]
  local buffDuration = not profile[prefix .. "BuffNoDurationLimit"] and profile[prefix .. "BuffMaxDuration"]
  local debuffDuration = not profile[prefix .. "DebuffNoDurationLimit"] and profile[prefix .. "DebuffMaxDuration"]
  for _, group in ipairs(groups) do
    local maxDuration
    if ssub(group.filter, 1, 7) == "HELPFUL" then
      group.maxFrameCount, maxDuration = buffLimit, buffDuration
    else
      group.maxFrameCount, maxDuration = debuffLimit, debuffDuration
    end
    group.candidates.maxDuration = durationForGroup(group, maxDuration, profile.hidePermanent)
  end
end

local function compare(order, a, b)
  if order == "mine" and a.mine ~= b.mine then
    return a.mine
  end
  if order == "listed" and a.exact ~= b.exact then
    return a.exact
  end
  if order == "larger" and a.style.scale ~= b.style.scale then
    return a.style.scale > b.style.scale
  end
  return a.order < b.order
end

function ModernRules:UpdateDurationLimit(groups, helpful, limit, hidePermanent)
  local changed = {}
  for index, group in ipairs(groups) do
    if (ssub(group.filter, 1, 7) == "HELPFUL") == helpful then
      local duration = durationForGroup(group, limit, hidePermanent)
      if group.candidates.maxDuration ~= duration then
        group.candidates.maxDuration = duration
        changed[#changed + 1] = index
      end
    end
  end
  return changed
end

function ModernRules:SortGroups(groups, order)
  tsort(groups, GenerateClosure(compare, order or "mine"))
end

function ModernRules:Build(profile, friendly)
  local groups = {}
  addExact(groups, profile, friendly)
  addBroad(groups, profile, friendly)
  limitGroups(groups, profile, friendly)
  ModernRules:SortGroups(groups, profile.modernGroupOrder)
  return groups
end
