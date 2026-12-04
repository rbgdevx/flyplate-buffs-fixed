local H = dofile("tests/helpers.lua")
local function boot(interface)
  local state = H.environment(interface)
  H.loadAddon(state)
  return state, state.ns
end
local function aura(id, mine, helpful)
  return {
    auraInstanceID = id,
    spellId = id,
    name = "Shadow Word: Pain",
    sourceUnit = mine and "player" or "other",
    isHelpful = helpful or false,
    isHarmful = not helpful,
    applications = 1,
    duration = 18,
    expirationTime = 110,
    icon = 1,
  }
end
for _, interface in ipairs({ 11509, 20506, 50504 }) do
  local state, ns = boot(interface)
  local p = ns.db.profile
  p.Spells = { [589] = { show = 1, spellID = 589, name = "Shadow Word: Pain", scale = 1.5 } }
  p.ignoredDefaultSpells = {}
  p.showDebuffs = 4
  ns.SpellRules:Rebuild(p)
  H.equal(ns.ClassicRules:Evaluate(p, aura(589, false), false), nil, "Mine only gates listed spells")
  local mine = assert(ns.ClassicRules:Evaluate(p, aura(589, true), false))
  H.equal(mine.scale, 1.5, "individual spell scale overrides My auras Scale")
  p.showDebuffs = 5
  H.equal(ns.ClassicRules:Evaluate(p, aura(589, true), false), nil, "None gates listed spells")
  p.showDebuffs = 3
  assert(ns.ClassicRules:Evaluate(p, aura(594, false), false), "name fallback covers other ranks")
  p.Spells[589].checkID = true
  ns.SpellRules:Rebuild(p)
  H.equal(ns.ClassicRules:Evaluate(p, aura(594, false), false), nil, "checkID is exact")
  p.Spells[589].show = 4
  assert(ns.ClassicRules:Evaluate(p, aura(589, false), true))
  H.equal(ns.ClassicRules:Evaluate(p, aura(589, false), false), nil)
  p.Spells[589].show = 5
  assert(ns.ClassicRules:Evaluate(p, aura(589, false), false))
  H.equal(ns.ClassicRules:Evaluate(p, aura(589, false), true), nil)
  p.Spells[589].show = 1
  local permanent = aura(589, true)
  permanent.duration = 0
  assert(ns.ClassicRules:Evaluate(p, permanent, false), "listed permanent spell overrides hidePermanent")
  p.Spells = {}
  p.showDebuffs = 1
  ns.SpellRules:Rebuild(p)
  H.equal(ns.ClassicRules:Evaluate(p, permanent, false), nil)
  local records = {
    { my = false, type = "HARMFUL", scale = 1, aura = aura(1, false) },
    { my = true, type = "HARMFUL", scale = 2, aura = aura(2, true) },
  }
  p.sortMode = { "my", "scale", "type", "expiration" }
  ns.ClassicRules:Sort(p, records)
  H.equal(records[1].my, true)
  p.sortMode[1.5] = true
  ns.ClassicRules:Sort(p, records)
  H.equal(records[1].my, false)
  print("Classic matching and sorting:", interface)
end
local function included(groups, id, mine)
  for _, group in ipairs(groups) do
    if group.candidates.includeSpellIDs and group.candidates.includeSpellIDs[id] and group.mine == mine then
      return true
    end
  end
  return false
end
local state, ns = boot(16001)
local p = ns.db.profile
p.enemyDebuffScale, p.myScale = 1.5, 0.2
H.equal(ns.Appearance:Spell(p, nil, false, "enemyDebuff").scale, 1.5)
assert(math.abs(ns.Appearance:Spell(p, nil, true, "enemyDebuff").scale - 1.8) < 0.0001)
H.equal(ns.Appearance:Spell(p, { scale = 2 }, true, "enemyDebuff").scale, 2)
H.equal(ns.Appearance:Spell(p, { scale = 1 }, true, "enemyDebuff").scale, 1)
H.equal(ns.Appearance:Spell(p, {}, true, "enemyDebuff").scale, 1)
H.equal(ns.Appearance:Spell(p, { scale = false }, true, "enemyDebuff").scale, 1)
p.Spells = {
  [970] = { spellID = 970, name = "Shadow Word: Pain", show = 1, scale = 1 },
  [594] = { spellID = 594, name = "Shadow Word: Pain", show = 3, checkID = true },
}
p.ignoredDefaultSpells = {}
p.showDebuffs = 2
ns.SpellRules:Rebuild(p)
local groups = ns.ModernRules:Build(p, false)
assert(included(groups, 589, false), "bundled all ranks include alternate ranks")
assert(not included(groups, 594, true), "explicit Never wins over expanded family")
p.showDebuffs = 4
groups = ns.ModernRules:Build(p, false)
assert(included(groups, 589, true))
assert(not included(groups, 589, false))
p.showDebuffs = 5
assert(#ns.ModernRules:Build(p, false) == 0)
p.showBuffs = 1
for _, group in ipairs(ns.ModernRules:Build(p, false)) do
  assert(
    not group.candidates.includeSpellIDs and not group.candidates.excludeSpellIDs,
    "enemy buffs cannot use individual ID filters"
  )
end
p.showDebuffs = 2
p.showBuffs = 3
p.Spells[970].show = 4
assert(not included(ns.ModernRules:Build(p, false), 970, true))
assert(included(ns.ModernRules:Build(p, true), 970, true))
p.Spells[970].show = 5
assert(not included(ns.ModernRules:Build(p, true), 970, true))
local info = assert(ns.SpellLookup:Resolve("viper sting"))
assert(info.spellID > 0)
assert(not ns.SpellLookup:Resolve("invalid spell name"))
assert(not ns.SpellLookup:Resolve("-1"))
assert(not ns.SpellLookup:Resolve("3.5"))
local results = ns.SpellSearch:List(p, "[")
H.equal(#results, 0, "literal search does not interpret patterns")
print("Modern native filters, rank precedence, literal search and lookup passed")

for _, interface in ipairs({ 120100, 16001 }) do
  local _, addon = boot(interface)
  local profile = addon.db.profile
  profile.Spells = {}
  profile.ignoredDefaultSpells = {}
  profile.showDebuffs, profile.showBuffs = 1, 5
  profile.dispelTypes = { all = false, Magic = true }
  addon.SpellRules:Rebuild(profile)
  local groups = addon.ModernRules:Build(profile, false)
  local unlisted = groups[#groups]
  assert(unlisted.candidates.includeDispelTypes.Magic)
  profile.showBuffs = 1
  profile.modernEnemyBuffs = { mode = "categories", categories = { defensive = true } }
  for _, friendly in ipairs({ false, true }) do
    local helpful, harmful = false, false
    for _, group in ipairs(addon.ModernRules:Build(profile, friendly)) do
      if not group.exact then
        assert(group.candidates.includeDispelTypes.Magic)
        if group.filter:match("^HELPFUL") then
          helpful = true
          assert(friendly or group.filter:find("BIG_DEFENSIVE", 1, true))
        else
          harmful = true
        end
      end
    end
    assert(helpful and harmful)
  end
  profile.showBuffs = 5
  profile.modernEnemyBuffs = { mode = "inherit" }
  profile.dispelTypes = { all = false, noDispelType = true }
  groups = addon.ModernRules:Build(profile, false)
  unlisted = groups[#groups]
  assert(unlisted.candidates.excludeDispelTypes.Magic)
  assert(not unlisted.candidates.includeDispelTypes)
  profile.Spells = { [118] = { spellID = 118, name = "Polymorph", show = 1 } }
  addon.SpellRules:Rebuild(profile)
  groups = addon.ModernRules:Build(profile, false)
  local listed = groups[1]
  assert(not listed.candidates.excludeDispelTypes, "listed spells bypass the dispel type filter by default")
  profile.Spells[118].respectDispelTypeFilter = true
  groups = addon.ModernRules:Build(profile, false)
  listed = groups[1]
  assert(listed.candidates.excludeDispelTypes.Magic, "opted-in listed spells respect the dispel type filter")
  print("Dispel type filters and spell opt-in:", interface)
end

for _, interface in ipairs({ 120100, 16001 }) do
  local fixture, addon = boot(interface)
  local profile = addon.db.profile
  profile.Spells = {
    [118] = { spellID = 118, show = 1 },
    [970] = { spellID = 970, show = 3, checkID = true },
  }
  profile.showDebuffs, profile.showBuffs = 2, 2
  profile.modernEnemyBuffs, profile.modernFriendlyDebuffs = { mode = "none" }, { mode = "none" }
  addon.SpellRules:Rebuild(profile)
  for _, friendly in ipairs({ false, true }) do
    local category = friendly and "friendlyBuffCategories" or "enemyDebuffCategories"
    local key = friendly and "defensive" or "crowdControl"
    local filter = friendly and "BIG_DEFENSIVE" or "CROWD_CONTROL"
    local mode = friendly and "showBuffs" or "showDebuffs"
    profile[category][key] = false
    for _, group in ipairs(addon.ModernRules:Build(profile, friendly)) do
      assert(not group.filter:find("|!" .. filter, 1, true), "category choices only affect Selected categories")
    end
    profile[category] = {}
    profile[mode] = 6
    local listed = addon.ModernRules:Build(profile, friendly)
    assert(included(listed, 118, true) and included(listed, 118, false))
    assert(not included(listed, 970, true) and not included(listed, 970, false))
    for _, group in ipairs(listed) do
      assert(group.exact, "empty categories show only allowed listed spells")
    end
    local options = fixture.registry:GetOptionsTable("flyPlateBuffsFixed")("dialog", "Test-1.0")
    local toggles = options.args.display.args[friendly and "friendlyBuffs" or "enemyDebuffs"].args.categories.args
    for choice in pairs(toggles) do
      profile[category][choice] = true
      local groups = addon.ModernRules:Build(profile, friendly)
      H.equal(#groups, #listed + (choice == "mine" and 1 or 2), choice)
      for _, group in ipairs(groups) do
        if not group.exact then
          assert(group.candidates.excludeSpellIDs[118], "a listed spell cannot appear twice")
          assert(group.candidates.excludeSpellIDs[970], "a selected category cannot show a Never rule")
        end
      end
      profile[category][choice] = nil
    end
    profile[category][key], profile[category].boss = true, true
    local groups = addon.ModernRules:Build(profile, friendly)
    H.equal(#groups, #listed + 4)
    for _, group in ipairs(groups) do
      if group.candidates.isBossAura then
        assert(group.filter:find("|!" .. filter, 1, true), "a matching boss aura appears once")
      elseif not group.exact then
        assert(group.filter:find("|" .. filter, 1, true))
      end
    end
    local broadKey = friendly and "modernEnemyBuffs" or "modernFriendlyDebuffs"
    profile[broadKey].mode = "inherit"
    local inherited = addon.ModernRules:Build(profile, not friendly)
    local matched = 0
    for _, group in ipairs(inherited) do
      if group.filter:match("^" .. (friendly and "HELPFUL" or "HARMFUL")) then
        assert(group.filter:find(filter, 1, true))
        assert(not group.candidates.excludeSpellIDs, "inheriting categories does not inherit the spell list")
        matched = matched + 1
      end
    end
    H.equal(matched, 4)
    profile[broadKey].mode = "none"
    profile[mode] = 2
  end
  print("Selected categories, overlapping matches, inheritance and other show modes:", interface)
end
