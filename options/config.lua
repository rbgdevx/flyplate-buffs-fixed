local addonName, fPB = ...

local InCombatLockdown = InCombatLockdown
local GetAddOnMetadata = C_AddOns.GetAddOnMetadata
local GetCVar = C_CVar.GetCVar
local tonumber = tonumber
local unpack = unpack

local Blizzard = fPB.Blizzard
local Client = fPB.Client
local Fonts = fPB.Fonts
local L = fPB.L
local NameplateTest = fPB.NameplateTest
local Options = fPB.Options
local ProfileOptions = fPB.ProfileOptions
local SpellOptions = fPB.SpellOptions
local Preview = fPB.Preview
local Settings = fPB.Settings

local anchors = {
  TOPLEFT = "Top left",
  TOP = "Top",
  TOPRIGHT = "Top right",
  LEFT = "Left",
  CENTER = "Center",
  RIGHT = "Right",
  BOTTOMLEFT = "Bottom left",
  BOTTOM = "Bottom",
  BOTTOMRIGHT = "Bottom right",
}

local modes = { L["All + spell styles"], L["Mine + spell list"], L["Spell list only"], L["Mine only"], L["None"] }
if Client.modern then
  modes[6] = L["Selected categories"]
end

local debuffCategoryOptions = Client.modern
  and {
    crowdControl = { type = "toggle", name = L["Crowd control"], order = 1, width = "relative", relWidth = 1 / 3 },
    dispellable = { type = "toggle", name = L["Dispellable"], order = 2, width = "relative", relWidth = 1 / 3 },
    priority = { type = "toggle", name = L["Priority debuffs"], order = 3, width = "relative", relWidth = 1 / 3 },
    playerDispellable = {
      type = "toggle",
      name = L["Dispellable by you"],
      order = 4,
      width = "relative",
      relWidth = 1 / 3,
    },
    canApply = { type = "toggle", name = L["Auras you can apply"], order = 5, width = "relative", relWidth = 1 / 3 },
    boss = { type = "toggle", name = L["Boss auras"], order = 6, width = "relative", relWidth = 1 / 3 },
    role = { type = "toggle", name = L["Role auras"], order = 7, width = "relative", relWidth = 1 / 3 },
    raidInCombat = {
      type = "toggle",
      name = L["Shown on raid frames in combat"],
      order = 8,
      width = "relative",
      relWidth = 1 / 3,
    },
    raidDispellable = {
      type = "toggle",
      name = L["Dispellable by your raid"],
      order = 9,
      width = "relative",
      relWidth = 1 / 3,
    },
    nameplateShowAll = {
      type = "toggle",
      name = L["Flagged for all nameplates"],
      order = 10,
      width = "relative",
      relWidth = 1 / 3,
    },
    nameplateShowPersonal = {
      type = "toggle",
      name = L["Flagged for personal nameplate display"],
      order = 11,
      width = "relative",
      relWidth = 1 / 3,
    },
    mine = { type = "toggle", name = L["Cast by you or your pet"], order = 12, width = "relative", relWidth = 1 / 3 },
  }

local buffCategoryOptions = Client.modern
  and {
    defensive = { type = "toggle", name = L["Big defensives"], order = 1, width = "relative", relWidth = 1 / 3 },
    important = { type = "toggle", name = L["Important auras"], order = 2, width = "relative", relWidth = 1 / 3 },
    external = { type = "toggle", name = L["External defensives"], order = 3, width = "relative", relWidth = 1 / 3 },
    dispellable = { type = "toggle", name = L["Dispellable"], order = 4, width = "relative", relWidth = 1 / 3 },
    stealable = { type = "toggle", name = L["Stealable buffs"], order = 5, width = "relative", relWidth = 1 / 3 },
    canApply = { type = "toggle", name = L["Auras you can apply"], order = 6, width = "relative", relWidth = 1 / 3 },
    cancelable = { type = "toggle", name = L["Cancelable buffs"], order = 7, width = "relative", relWidth = 1 / 3 },
    boss = { type = "toggle", name = L["Boss auras"], order = 8, width = "relative", relWidth = 1 / 3 },
    role = { type = "toggle", name = L["Role auras"], order = 9, width = "relative", relWidth = 1 / 3 },
    raidInCombat = {
      type = "toggle",
      name = L["Shown on raid frames in combat"],
      order = 10,
      width = "relative",
      relWidth = 1 / 3,
    },
    raidDispellable = {
      type = "toggle",
      name = L["Dispellable by your raid"],
      order = 11,
      width = "relative",
      relWidth = 1 / 3,
    },
    nameplateShowAll = {
      type = "toggle",
      name = L["Flagged for all nameplates"],
      order = 12,
      width = "relative",
      relWidth = 1 / 3,
    },
    nameplateShowPersonal = {
      type = "toggle",
      name = L["Flagged for personal nameplate display"],
      order = 13,
      width = "relative",
      relWidth = 1 / 3,
    },
    mine = { type = "toggle", name = L["Cast by you or your pet"], order = 14, width = "relative", relWidth = 1 / 3 },
  }

local myScale = {
  type = "range",
  name = L["My auras Scale"],
  order = 1,
  width = 1.5,
  min = 0.2,
  max = 3,
  step = 0.05,
  get = function()
    return 1 + fPB.db.profile.myScale
  end,
  set = function(_, value)
    fPB.db.profile.myScale = (value * 100 - 100) / 100
    Options:Changed()
  end,
  desc = L[Client.modern and "Multiplies your category scale. At 1.2, a 30-pixel icon becomes 36 pixels." or "Scales your auras from Icon width and Icon height."],
}

local priorities = {
  disable = L["None"],
  my = L["Mine first"],
  expiration = L["Expiration"],
  type = L["Aura type"],
  scale = L["Icon scale"],
}

fPB.AceConfig = {
  type = "group",
  name = addonName .. " v" .. GetAddOnMetadata(addonName, "Version"),
  childGroups = "tab",
  get = function(info)
    local key = info[#info]
    local profile = fPB.db.profile
    if key == "modernSortMethod" then
      return profile[key] or "ExpirationOnly"
    end
    if key == "modernGroupOrder" then
      return profile[key] or "mine"
    end
    return profile[key]
  end,
  set = function(info, value)
    fPB.db.profile[info[#info]] = value
    Options:Changed()
  end,
  disabled = InCombatLockdown,
  args = {
    preview = {
      type = "execute",
      name = function()
        return Preview:IsShown() and "Stop preview" or "Preview window"
      end,
      order = 0,
      func = function()
        Options:TogglePreview()
      end,
    },
    testNameplates = {
      type = "execute",
      name = function()
        return NameplateTest.requested and "Stop testing" or "Test on nameplates"
      end,
      order = 0.5,
      disabled = function()
        return NameplateTest:IsDisabled()
      end,
      func = function()
        NameplateTest:Toggle()
        Options:Refresh()
      end,
    },
    display = {
      type = "group",
      name = L["Display"],
      order = 1,
      args = {
        enemyDebuffs = Client.modern
            and {
              type = "group",
              name = L["Enemy debuffs"],
              order = 1,
              inline = true,
              args = {
                enemyDebuffLimit = {
                  type = "range",
                  name = L["Maximum icons per group"],
                  order = 2,
                  width = 1.5,
                  min = 1,
                  max = 10,
                  step = 1,
                  desc = L["Each group can display this many icons. Multiple groups can show more icons above one nameplate."],
                  disabled = function()
                    return InCombatLockdown() or fPB.db.profile.enemyDebuffUnlimited
                  end,
                },
                enemyDebuffUnlimited = {
                  type = "toggle",
                  name = L["Unlimited"],
                  order = 3,
                  width = 0.75,
                  confirm = function(_, value)
                    return value
                  end,
                  confirmText = L["Unlimited icons may impact performance."],
                },
                enemyDebuffMaxDuration = {
                  type = "range",
                  name = L["Maximum debuff duration (seconds)"],
                  order = 4,
                  width = 1.5,
                  min = 1,
                  max = 120,
                  step = 1,
                  desc = L["Uses the full duration, not the time left. Permanent auras are hidden while a limit is set."],
                  disabled = function()
                    return InCombatLockdown() or fPB.db.profile.enemyDebuffNoDurationLimit
                  end,
                  set = function(info, value)
                    local profile, key = fPB.db.profile, info[#info]
                    if profile[key] ~= value then
                      profile[key] = value
                      Settings:ApplyDurationLimit("enemyDebuff", false, false)
                      Options:RefreshDurationControls(info)
                    end
                  end,
                },
                enemyDebuffNoDurationLimit = {
                  type = "toggle",
                  name = L["Unlimited"],
                  order = 5,
                  width = 0.75,
                  set = function(info, value)
                    local profile, key = fPB.db.profile, info[#info]
                    if profile[key] ~= value then
                      profile[key] = value
                      Settings:ApplyDurationLimit("enemyDebuff", false, false)
                      Options:RefreshDurationControls(info)
                    end
                  end,
                },
                showSpacing = { name = " ", type = "description", order = 6, width = "full" },
                showDebuffs = { type = "select", name = L["Show"], order = 7, width = "double", values = modes },
                categoriesSpacing = { name = " ", type = "description", order = 8, width = "full" },
                categoriesNote = {
                  type = "description",
                  name = L['Set Show to "Selected categories" then check the categories you want to see (spells in your list still show).'],
                  order = 9,
                  width = "full",
                },
                categories = {
                  type = "group",
                  name = "",
                  inline = true,
                  order = 10,
                  disabled = function()
                    return InCombatLockdown() or fPB.db.profile.showDebuffs ~= 6
                  end,
                  get = function(info)
                    return fPB.db.profile.enemyDebuffCategories[info[#info]] == true
                  end,
                  set = function(info, value)
                    fPB.db.profile.enemyDebuffCategories[info[#info]] = value
                    Options:Changed()
                  end,
                  args = debuffCategoryOptions,
                },
              },
            }
          or nil,
        enemyBuffs = Client.modern
            and {
              type = "group",
              name = L["Enemy buffs"],
              order = 2,
              inline = true,
              args = {
                enemyBuffLimit = {
                  type = "range",
                  name = L["Maximum icons per group"],
                  order = 2,
                  width = 1.5,
                  min = 1,
                  max = 10,
                  step = 1,
                  desc = L["Each group can display this many icons. Multiple groups can show more icons above one nameplate."],
                  disabled = function()
                    return InCombatLockdown() or fPB.db.profile.enemyBuffUnlimited
                  end,
                },
                enemyBuffUnlimited = {
                  type = "toggle",
                  name = L["Unlimited"],
                  order = 3,
                  width = 0.75,
                  confirm = function(_, value)
                    return value
                  end,
                  confirmText = L["Unlimited icons may impact performance."],
                },
                enemyBuffMaxDuration = {
                  type = "range",
                  name = L["Maximum buff duration (seconds)"],
                  order = 4,
                  width = 1.5,
                  min = 1,
                  max = 120,
                  step = 1,
                  desc = L["Uses the full duration, not the time left. Permanent auras are hidden while a limit is set."],
                  disabled = function()
                    return InCombatLockdown() or fPB.db.profile.enemyBuffNoDurationLimit
                  end,
                  set = function(info, value)
                    local profile, key = fPB.db.profile, info[#info]
                    if profile[key] ~= value then
                      profile[key] = value
                      Settings:ApplyDurationLimit("enemyBuff", false, true)
                      Options:RefreshDurationControls(info)
                    end
                  end,
                },
                enemyBuffNoDurationLimit = {
                  type = "toggle",
                  name = L["Unlimited"],
                  order = 5,
                  width = 0.75,
                  set = function(info, value)
                    local profile, key = fPB.db.profile, info[#info]
                    if profile[key] ~= value then
                      profile[key] = value
                      Settings:ApplyDurationLimit("enemyBuff", false, true)
                      Options:RefreshDurationControls(info)
                    end
                  end,
                },
                showSpacing = { name = " ", type = "description", order = 6, width = "full" },
                mode = {
                  type = "select",
                  name = L["Show"],
                  order = 7,
                  width = "double",
                  values = {
                    inherit = L["Use friendly buffs setting"],
                    all = L["All"],
                    mine = L["Only mine"],
                    categories = L["Selected categories"],
                    none = L["None"],
                  },
                  get = function()
                    local settings = fPB.db.profile.modernEnemyBuffs
                    return settings and settings.mode or "inherit"
                  end,
                  set = function(_, value)
                    local profile = fPB.db.profile
                    profile.modernEnemyBuffs = profile.modernEnemyBuffs or { categories = {} }
                    profile.modernEnemyBuffs.mode = value
                    Options:Changed()
                  end,
                },
                categoriesSpacing = { name = " ", type = "description", order = 8, width = "full" },
                categoriesNote = {
                  type = "description",
                  name = L['Set Show to "Selected categories" then check the categories you want to see.'],
                  order = 9,
                  width = "full",
                },
                categories = {
                  type = "group",
                  name = "",
                  inline = true,
                  order = 10,
                  disabled = function()
                    local settings = fPB.db.profile.modernEnemyBuffs
                    return InCombatLockdown() or not settings or settings.mode ~= "categories"
                  end,
                  get = function(info)
                    local settings = fPB.db.profile.modernEnemyBuffs
                    return settings and settings.categories[info[#info]] == true or false
                  end,
                  set = function(info, value)
                    local profile = fPB.db.profile
                    profile.modernEnemyBuffs = profile.modernEnemyBuffs or { mode = "inherit", categories = {} }
                    profile.modernEnemyBuffs.categories[info[#info]] = value
                    Options:Changed()
                  end,
                  args = buffCategoryOptions,
                },
              },
            }
          or nil,
        friendlyDebuffs = Client.modern
            and {
              type = "group",
              name = L["Friendly debuffs"],
              order = 3,
              inline = true,
              args = {
                friendlyDebuffLimit = {
                  type = "range",
                  name = L["Maximum icons per group"],
                  order = 2,
                  width = 1.5,
                  min = 1,
                  max = 10,
                  step = 1,
                  desc = L["Each group can display this many icons. Multiple groups can show more icons above one nameplate."],
                  disabled = function()
                    return InCombatLockdown() or fPB.db.profile.friendlyDebuffUnlimited
                  end,
                },
                friendlyDebuffUnlimited = {
                  type = "toggle",
                  name = L["Unlimited"],
                  order = 3,
                  width = 0.75,
                  confirm = function(_, value)
                    return value
                  end,
                  confirmText = L["Unlimited icons may impact performance."],
                },
                friendlyDebuffMaxDuration = {
                  type = "range",
                  name = L["Maximum debuff duration (seconds)"],
                  order = 4,
                  width = 1.5,
                  min = 1,
                  max = 120,
                  step = 1,
                  desc = L["Uses the full duration, not the time left. Permanent auras are hidden while a limit is set."],
                  disabled = function()
                    return InCombatLockdown() or fPB.db.profile.friendlyDebuffNoDurationLimit
                  end,
                  set = function(info, value)
                    local profile, key = fPB.db.profile, info[#info]
                    if profile[key] ~= value then
                      profile[key] = value
                      Settings:ApplyDurationLimit("friendlyDebuff", true, false)
                      Options:RefreshDurationControls(info)
                    end
                  end,
                },
                friendlyDebuffNoDurationLimit = {
                  type = "toggle",
                  name = L["Unlimited"],
                  order = 5,
                  width = 0.75,
                  set = function(info, value)
                    local profile, key = fPB.db.profile, info[#info]
                    if profile[key] ~= value then
                      profile[key] = value
                      Settings:ApplyDurationLimit("friendlyDebuff", true, false)
                      Options:RefreshDurationControls(info)
                    end
                  end,
                },
                showSpacing = { name = " ", type = "description", order = 6, width = "full" },
                mode = {
                  type = "select",
                  name = L["Show"],
                  order = 7,
                  width = "double",
                  values = {
                    inherit = L["Use enemy debuffs setting"],
                    all = L["All"],
                    mine = L["Only mine"],
                    categories = L["Selected categories"],
                    none = L["None"],
                  },
                  get = function()
                    local settings = fPB.db.profile.modernFriendlyDebuffs
                    return settings and settings.mode or "inherit"
                  end,
                  set = function(_, value)
                    local profile = fPB.db.profile
                    profile.modernFriendlyDebuffs = profile.modernFriendlyDebuffs or { categories = {} }
                    profile.modernFriendlyDebuffs.mode = value
                    Options:Changed()
                  end,
                },
                categoriesSpacing = { name = " ", type = "description", order = 8, width = "full" },
                categoriesNote = {
                  type = "description",
                  name = L['Set Show to "Selected categories" then check the categories you want to see.'],
                  order = 9,
                  width = "full",
                },
                categories = {
                  type = "group",
                  name = "",
                  inline = true,
                  order = 10,
                  disabled = function()
                    local settings = fPB.db.profile.modernFriendlyDebuffs
                    return InCombatLockdown() or not settings or settings.mode ~= "categories"
                  end,
                  get = function(info)
                    local settings = fPB.db.profile.modernFriendlyDebuffs
                    return settings and settings.categories[info[#info]] == true or false
                  end,
                  set = function(info, value)
                    local profile = fPB.db.profile
                    profile.modernFriendlyDebuffs = profile.modernFriendlyDebuffs
                      or { mode = "inherit", categories = {} }
                    profile.modernFriendlyDebuffs.categories[info[#info]] = value
                    Options:Changed()
                  end,
                  args = debuffCategoryOptions,
                },
              },
            }
          or nil,
        friendlyBuffs = Client.modern
            and {
              type = "group",
              name = L["Friendly buffs"],
              order = 4,
              inline = true,
              args = {
                friendlyBuffLimit = {
                  type = "range",
                  name = L["Maximum icons per group"],
                  order = 2,
                  width = 1.5,
                  min = 1,
                  max = 10,
                  step = 1,
                  desc = L["Each group can display this many icons. Multiple groups can show more icons above one nameplate."],
                  disabled = function()
                    return InCombatLockdown() or fPB.db.profile.friendlyBuffUnlimited
                  end,
                },
                friendlyBuffUnlimited = {
                  type = "toggle",
                  name = L["Unlimited"],
                  order = 3,
                  width = 0.75,
                  confirm = function(_, value)
                    return value
                  end,
                  confirmText = L["Unlimited icons may impact performance."],
                },
                friendlyBuffMaxDuration = {
                  type = "range",
                  name = L["Maximum buff duration (seconds)"],
                  order = 4,
                  width = 1.5,
                  min = 1,
                  max = 120,
                  step = 1,
                  desc = L["Uses the full duration, not the time left. Permanent auras are hidden while a limit is set."],
                  disabled = function()
                    return InCombatLockdown() or fPB.db.profile.friendlyBuffNoDurationLimit
                  end,
                  set = function(info, value)
                    local profile, key = fPB.db.profile, info[#info]
                    if profile[key] ~= value then
                      profile[key] = value
                      Settings:ApplyDurationLimit("friendlyBuff", true, true)
                      Options:RefreshDurationControls(info)
                    end
                  end,
                },
                friendlyBuffNoDurationLimit = {
                  type = "toggle",
                  name = L["Unlimited"],
                  order = 5,
                  width = 0.75,
                  set = function(info, value)
                    local profile, key = fPB.db.profile, info[#info]
                    if profile[key] ~= value then
                      profile[key] = value
                      Settings:ApplyDurationLimit("friendlyBuff", true, true)
                      Options:RefreshDurationControls(info)
                    end
                  end,
                },
                showSpacing = { name = " ", type = "description", order = 6, width = "full" },
                showBuffs = { type = "select", name = L["Show"], order = 7, width = "double", values = modes },
                categoriesSpacing = { name = " ", type = "description", order = 8, width = "full" },
                categoriesNote = {
                  type = "description",
                  name = L['Set Show to "Selected categories" then check the categories you want to see (spells in your list still show).'],
                  order = 9,
                  width = "full",
                },
                categories = {
                  type = "group",
                  name = "",
                  inline = true,
                  order = 10,
                  disabled = function()
                    return InCombatLockdown() or fPB.db.profile.showBuffs ~= 6
                  end,
                  get = function(info)
                    return fPB.db.profile.friendlyBuffCategories[info[#info]] == true
                  end,
                  set = function(info, value)
                    fPB.db.profile.friendlyBuffCategories[info[#info]] = value
                    Options:Changed()
                  end,
                  args = buffCategoryOptions,
                },
              },
            }
          or nil,
        dispelTypes = Client.modern and {
          type = "group",
          name = L["Dispel types"],
          order = 4.5,
          inline = true,
          args = {
            dispelTypeAll = {
              type = "toggle",
              name = L["All"],
              order = 1,
              width = "relative",
              relWidth = 1 / 3,
              get = function()
                return fPB.db.profile.dispelTypes.all == true
              end,
              set = function(_, value)
                fPB.db.profile.dispelTypes.all = value
                Options:Changed()
              end,
            },
            dispelTypeMagic = {
              type = "toggle",
              name = L["Magic"],
              order = 2,
              width = "relative",
              relWidth = 1 / 3,
              get = function()
                return fPB.db.profile.dispelTypes.Magic == true
              end,
              set = function(_, value)
                fPB.db.profile.dispelTypes.Magic = value
                Options:Changed()
              end,
              disabled = function()
                return InCombatLockdown() or fPB.db.profile.dispelTypes.all == true
              end,
            },
            dispelTypeCurse = {
              type = "toggle",
              name = L["Curse"],
              order = 3,
              width = "relative",
              relWidth = 1 / 3,
              get = function()
                return fPB.db.profile.dispelTypes.Curse == true
              end,
              set = function(_, value)
                fPB.db.profile.dispelTypes.Curse = value
                Options:Changed()
              end,
              disabled = function()
                return InCombatLockdown() or fPB.db.profile.dispelTypes.all == true
              end,
            },
            dispelTypeDisease = {
              type = "toggle",
              name = L["Disease"],
              order = 4,
              width = "relative",
              relWidth = 1 / 3,
              get = function()
                return fPB.db.profile.dispelTypes.Disease == true
              end,
              set = function(_, value)
                fPB.db.profile.dispelTypes.Disease = value
                Options:Changed()
              end,
              disabled = function()
                return InCombatLockdown() or fPB.db.profile.dispelTypes.all == true
              end,
            },
            dispelTypePoison = {
              type = "toggle",
              name = L["Poison"],
              order = 5,
              width = "relative",
              relWidth = 1 / 3,
              get = function()
                return fPB.db.profile.dispelTypes.Poison == true
              end,
              set = function(_, value)
                fPB.db.profile.dispelTypes.Poison = value
                Options:Changed()
              end,
              disabled = function()
                return InCombatLockdown() or fPB.db.profile.dispelTypes.all == true
              end,
            },
            dispelTypeEnrage = not Client.forever and {
              type = "toggle",
              name = L["Enrage"],
              order = 6,
              width = "relative",
              relWidth = 1 / 3,
              get = function()
                return fPB.db.profile.dispelTypes.Enrage == true
              end,
              set = function(_, value)
                fPB.db.profile.dispelTypes.Enrage = value
                Options:Changed()
              end,
              disabled = function()
                return InCombatLockdown() or fPB.db.profile.dispelTypes.all == true
              end,
            } or nil,
            dispelTypeBleed = not Client.forever and {
              type = "toggle",
              name = L["Bleed"],
              order = 7,
              width = "relative",
              relWidth = 1 / 3,
              get = function()
                return fPB.db.profile.dispelTypes.Bleed == true
              end,
              set = function(_, value)
                fPB.db.profile.dispelTypes.Bleed = value
                Options:Changed()
              end,
              disabled = function()
                return InCombatLockdown() or fPB.db.profile.dispelTypes.all == true
              end,
            } or nil,
            dispelTypeNo = {
              type = "toggle",
              name = L["No dispel type"],
              order = Client.forever and 6 or 8,
              width = "relative",
              relWidth = 1 / 3,
              get = function()
                return fPB.db.profile.dispelTypes.noDispelType == true
              end,
              set = function(_, value)
                fPB.db.profile.dispelTypes.noDispelType = value
                Options:Changed()
              end,
              disabled = function()
                return InCombatLockdown() or fPB.db.profile.dispelTypes.all == true
              end,
              desc = L["Includes auras without a dispel type, like Sprint."],
            },
          },
        } or nil,
        debuffsRow = not Client.modern
            and {
              type = "group",
              name = "",
              order = 1,
              inline = true,
              args = {
                showDebuffs = { type = "select", name = L["Show debuffs"], order = 1, width = 1.5, values = modes },
              },
            }
          or nil,
        buffsRow = not Client.modern
            and {
              type = "group",
              name = "",
              order = 2,
              inline = true,
              args = { showBuffs = { type = "select", name = L["Show buffs"], order = 1, width = 1.5, values = modes } },
            }
          or nil,
        general = {
          type = "group",
          name = L["General"],
          order = 5,
          inline = true,
          args = {
            settings = {
              type = "group",
              name = "",
              order = 1,
              inline = true,
              args = {
                hidePermanent = {
                  type = "toggle",
                  name = L["Hide unlisted permanent auras"],
                  order = 1,
                  width = "relative",
                  relWidth = 1 / 3,
                },
                showTooltip = {
                  type = "toggle",
                  name = L["Show tooltip"],
                  order = 2,
                  width = "relative",
                  relWidth = 1 / 3,
                },
                tooltipInCombat = {
                  type = "toggle",
                  name = L["Allow tooltips in combat"],
                  order = 3,
                  width = "relative",
                  relWidth = 1 / 3,
                  disabled = function()
                    return not fPB.db.profile.showTooltip
                  end,
                },
              },
            },
            visibility = {
              type = "group",
              name = "",
              order = 2,
              inline = true,
              args = {
                targetOnly = {
                  type = "toggle",
                  name = L["Target only"],
                  order = 1,
                  width = "relative",
                  relWidth = 1 / 3,
                },
                targetOnlySpacing = not Client.modern
                    and { type = "description", name = "", order = 1.01, width = 0.1 }
                  or nil,
                notHideOnPersonalResource = not Client.modern and {
                  type = "toggle",
                  name = L["Don't hide buffs on personal resource bar"],
                  order = 2,
                  width = 1.5,
                } or nil,
              },
            },
          },
        },
        units = {
          type = "group",
          name = L["Which nameplates?"],
          order = 20,
          inline = true,
          args = {
            relation = {
              type = "group",
              name = "",
              order = 1,
              inline = true,
              args = {
                showOnEnemy = {
                  type = "toggle",
                  name = L["Show on enemies"],
                  order = 1,
                  width = "relative",
                  relWidth = 1 / 3,
                },
                showOnFriend = {
                  type = "toggle",
                  name = L["Show on allies"],
                  order = 2,
                  width = "relative",
                  relWidth = 1 / 3,
                },
                showOnNeutral = {
                  type = "toggle",
                  name = L["Show on neutral units"],
                  order = 3,
                  width = "relative",
                  relWidth = 1 / 3,
                },
              },
            },
            types = {
              type = "group",
              name = "",
              order = 2,
              inline = true,
              args = {
                showOnPlayers = {
                  type = "toggle",
                  name = L["Show on players"],
                  order = 1,
                  width = "relative",
                  relWidth = 1 / 3,
                },
                showOnPets = {
                  type = "toggle",
                  name = L["Show on pets"],
                  order = 2,
                  width = "relative",
                  relWidth = 1 / 3,
                },
                showOnNPC = {
                  type = "toggle",
                  name = L["Show on NPCs"],
                  order = 3,
                  width = "relative",
                  relWidth = 1 / 3,
                },
              },
            },
          },
        },
        combat = {
          type = "group",
          name = L["Combat"],
          order = 30,
          inline = true,
          args = {
            settings = {
              type = "group",
              name = "",
              order = 1,
              inline = true,
              args = {
                showOnlyInCombat = {
                  type = "toggle",
                  name = L["Show only in combat"],
                  order = 1,
                  width = "relative",
                  relWidth = 1 / 3,
                },
                showUnitInCombat = {
                  type = "toggle",
                  name = L["Show only on units in combat"],
                  order = 2,
                  width = "relative",
                  relWidth = 1 / 3,
                },
              },
            },
          },
        },
      },
    },
    style = {
      type = "group",
      name = L["Style"],
      order = 2,
      args = {
        icons = {
          type = "group",
          name = L["Icons"],
          order = 1,
          inline = true,
          args = {
            size = {
              type = "group",
              name = "",
              order = 1,
              inline = true,
              args = {
                baseWidth = {
                  type = "range",
                  name = L["Icon width"],
                  order = 1,
                  width = 1.5,
                  min = 5,
                  max = 100,
                  step = 1,
                },
                baseWidthSpacing = { type = "description", name = "", order = 1.01, width = 0.1 },
                baseHeight = {
                  type = "range",
                  name = L["Icon height"],
                  order = 2,
                  width = 1.5,
                  min = 5,
                  max = 100,
                  step = 1,
                },
              },
            },
            effects = {
              type = "group",
              name = "",
              order = 2,
              inline = true,
              args = {
                cropTexture = { type = "toggle", name = L["Prevent stretched icons"], order = 1, width = 1.5 },
                cropTextureSpacing = { type = "description", name = "", order = 1.01, width = 0.1 },
                showStdSwipe = { type = "toggle", name = L["Show cooldown sweep"], order = 2, width = 1.5 },
                showStdSwipeSpacing = { type = "description", name = "", order = 2.01, width = 0.1 },
                showStdCooldown = { type = "toggle", name = L["Show cooldown numbers"], order = 3, width = 1.5 },
              },
            },
          },
        },
        duration = {
          type = "group",
          name = L["Duration"],
          order = 2,
          inline = true,
          args = {
            visibility = {
              type = "group",
              name = "",
              order = 1,
              inline = true,
              args = {
                showDuration = { type = "toggle", name = L["Show duration"], order = 1, width = 1.5 },
                showDurationSpacing = { type = "description", name = "", order = 1.01, width = 0.1 },
                showDecimals = { type = "toggle", name = L["Show decimals"], order = 2, width = 1.5 },
              },
            },
            text = {
              type = "group",
              name = "",
              order = 2,
              inline = true,
              args = {
                durationPosition = {
                  type = "select",
                  name = L["Duration position"],
                  order = 1,
                  width = 1.5,
                  values = { L["Below"], L["On icon"], L["Above"] },
                },
                durationPositionSpacing = { type = "description", name = "", order = 1.01, width = 0.1 },
                font = { type = "select", name = L["Duration font"], order = 2, width = 1.5, values = Fonts.GetChoices },
                fontSpacing = { type = "description", name = "", order = 2.01, width = 0.1 },
                durationSize = {
                  type = "range",
                  name = L["Duration font size"],
                  order = 3,
                  width = 1.5,
                  min = 6,
                  max = 40,
                  step = 1,
                },
              },
            },
            colors = {
              type = "group",
              name = "",
              order = 3,
              inline = true,
              args = {
                colorTransition = { type = "toggle", name = L["Color by time remaining"], order = 1, width = 1.5 },
                colorTransitionSpacing = { type = "description", name = "", order = 1.01, width = 0.1 },
                colorSingle = {
                  type = "color",
                  name = L["Duration color"],
                  order = 2,
                  width = 1.5,
                  get = function(info)
                    return unpack(fPB.db.profile[info[#info]])
                  end,
                  set = function(info, r, g, b)
                    fPB.db.profile[info[#info]] = { r, g, b }
                    Options:Changed()
                  end,
                },
              },
            },
            blink = not Client.modern and {
              type = "group",
              name = "",
              order = 4,
              inline = true,
              args = {
                blinkTimeleft = {
                  type = "range",
                  name = L["Blink when close to expiring"],
                  order = 1,
                  width = 1.5,
                  min = 0,
                  max = 0.5,
                  step = 0.05,
                  isPercent = true,
                  desc = L["Blink spell if below x% time left (only if it's below 60 seconds)"],
                },
              },
            } or nil,
          },
        },
        stacks = {
          type = "group",
          name = L["Stacks"],
          order = 3,
          inline = true,
          args = {
            text = {
              type = "group",
              name = "",
              order = 1,
              inline = true,
              args = {
                stackPosition = {
                  type = "select",
                  name = L["Stack position"],
                  order = 1,
                  width = 1.5,
                  values = { L["On icon"], L["Below"], L["Above"] },
                },
                stackPositionSpacing = { type = "description", name = "", order = 1.01, width = 0.1 },
                stackFont = {
                  type = "select",
                  name = L["Stack font"],
                  order = 2,
                  width = 1.5,
                  values = Fonts.GetChoices,
                },
                stackFontSpacing = { type = "description", name = "", order = 2.01, width = 0.1 },
                stackSize = {
                  type = "range",
                  name = L["Stack font size"],
                  order = 3,
                  width = 1.5,
                  min = 6,
                  max = 40,
                  step = 1,
                },
              },
            },
            stackColor = {
              type = "color",
              name = L["Stack color"],
              order = 2,
              width = 1.5,
              get = function(info)
                return unpack(fPB.db.profile[info[#info]])
              end,
              set = function(info, r, g, b)
                fPB.db.profile[info[#info]] = { r, g, b }
                Options:Changed()
              end,
            },
          },
        },
        scale = {
          type = "group",
          name = L["Scale"],
          order = 4,
          inline = true,
          args = {
            myScale = not Client.modern and myScale or nil,
            first = Client.modern
                and {
                  type = "group",
                  name = "",
                  order = 1,
                  inline = true,
                  args = {
                    myScale = myScale,
                    myScaleSpacing = { type = "description", name = "", order = 1.01, width = 0.1 },
                    enemyDebuffScale = {
                      type = "range",
                      name = L["Enemy debuffs Scale"],
                      order = 2,
                      width = 1.5,
                      min = 0.1,
                      max = 5,
                      step = 0.05,
                      desc = L["Scales this category from Icon width and Icon height. Your auras also use My auras Scale."],
                    },
                    enemyDebuffScaleSpacing = { type = "description", name = "", order = 2.01, width = 0.1 },
                    enemyBuffScale = {
                      type = "range",
                      name = L["Enemy buffs Scale"],
                      order = 3,
                      width = 1.5,
                      min = 0.1,
                      max = 5,
                      step = 0.05,
                      desc = L["Scales this category from Icon width and Icon height. Your auras also use My auras Scale."],
                    },
                  },
                }
              or nil,
            second = Client.modern
                and {
                  type = "group",
                  name = "",
                  order = 2,
                  inline = true,
                  args = {
                    friendlyDebuffScale = {
                      type = "range",
                      name = L["Friendly debuffs Scale"],
                      order = 1,
                      width = 1.5,
                      min = 0.1,
                      max = 5,
                      step = 0.05,
                      desc = L["Scales this category from Icon width and Icon height. Your auras also use My auras Scale."],
                    },
                    friendlyDebuffScaleSpacing = { type = "description", name = "", order = 1.01, width = 0.1 },
                    friendlyBuffScale = {
                      type = "range",
                      name = L["Friendly buffs Scale"],
                      order = 2,
                      width = 1.5,
                      min = 0.1,
                      max = 5,
                      step = 0.05,
                      desc = L["Scales this category from Icon width and Icon height. Your auras also use My auras Scale."],
                    },
                  },
                }
              or nil,
          },
        },
        borders = {
          type = "group",
          name = L["Borders"],
          order = 5,
          inline = true,
          args = {
            appearance = {
              type = "group",
              name = "",
              order = 1,
              inline = true,
              args = {
                borderStyle = {
                  type = "select",
                  name = L["Border style"],
                  order = 1,
                  width = 1.5,
                  values = { L["Square"], L["Blizzard"], L["None"] },
                },
                borderStyleSpacing = { type = "description", name = "", order = 1.01, width = 0.1 },
                colorizeBorder = { type = "toggle", name = L["Color by dispel type"], order = 2, width = 1.5 },
              },
            },
            colorBuff = {
              type = "color",
              name = L["Buff"],
              order = 2,
              width = 1.5,
              get = function()
                return unpack(fPB.db.profile.colorTypes.Buff)
              end,
              set = function(_, r, g, b)
                fPB.db.profile.colorTypes.Buff = { r, g, b }
                Options:Changed()
              end,
            },
            colornone = {
              type = "color",
              name = L["Other debuffs"],
              order = 3,
              width = 1.5,
              get = function()
                return unpack(fPB.db.profile.colorTypes.none)
              end,
              set = function(_, r, g, b)
                fPB.db.profile.colorTypes.none = { r, g, b }
                Options:Changed()
              end,
            },
            colorMagic = {
              type = "color",
              name = L["Magic"],
              order = 4,
              width = 1.5,
              get = function()
                return unpack(fPB.db.profile.colorTypes.Magic)
              end,
              set = function(_, r, g, b)
                fPB.db.profile.colorTypes.Magic = { r, g, b }
                Options:Changed()
              end,
            },
            colorCurse = {
              type = "color",
              name = L["Curse"],
              order = 5,
              width = 1.5,
              get = function()
                return unpack(fPB.db.profile.colorTypes.Curse)
              end,
              set = function(_, r, g, b)
                fPB.db.profile.colorTypes.Curse = { r, g, b }
                Options:Changed()
              end,
            },
            colorDisease = {
              type = "color",
              name = L["Disease"],
              order = 6,
              width = 1.5,
              get = function()
                return unpack(fPB.db.profile.colorTypes.Disease)
              end,
              set = function(_, r, g, b)
                fPB.db.profile.colorTypes.Disease = { r, g, b }
                Options:Changed()
              end,
            },
            colorPoison = {
              type = "color",
              name = L["Poison"],
              order = 7,
              width = 1.5,
              get = function()
                return unpack(fPB.db.profile.colorTypes.Poison)
              end,
              set = function(_, r, g, b)
                fPB.db.profile.colorTypes.Poison = { r, g, b }
                Options:Changed()
              end,
            },
          },
        },
      },
    },
    position = {
      type = "group",
      name = L["Position"],
      order = 3,
      args = {
        anchors = {
          type = "group",
          name = "",
          order = 1,
          inline = true,
          args = {
            buffAnchorPoint = { type = "select", name = L["Aura anchor"], order = 1, width = 1.5, values = anchors },
            buffAnchorPointSpacing = { type = "description", name = "", order = 1.01, width = 0.1 },
            plateAnchorPoint = {
              type = "select",
              name = L["Nameplate anchor"],
              order = 2,
              width = 1.5,
              values = anchors,
            },
          },
        },
        offsets = {
          type = "group",
          name = "",
          order = 2,
          inline = true,
          args = {
            xOffset = {
              type = "range",
              name = L["Horizontal offset"],
              order = 1,
              width = 1.5,
              min = -300,
              max = 300,
              step = 1,
            },
            xOffsetSpacing = { type = "description", name = "", order = 1.01, width = 0.1 },
            yOffset = {
              type = "range",
              name = L["Vertical offset"],
              order = 2,
              width = 1.5,
              min = -300,
              max = 300,
              step = 1,
            },
          },
        },
        limits = {
          type = "group",
          name = "",
          order = 3,
          inline = true,
          args = {
            buffPerLine = {
              type = "range",
              name = L[Client.modern and "Row width (base-size icons)" or "Icons per row"],
              order = 1,
              width = 1.5,
              min = 1,
              max = 30,
              step = 1,
              desc = Client.modern and L["Larger icons take more room. Rows grow upward."] or nil,
            },
            buffPerLineSpacing = not Client.modern and { type = "description", name = "", order = 1.01, width = 0.1 }
              or nil,
            numLines = not Client.modern
                and { type = "range", name = L["Maximum rows"], order = 2, width = 1.5, min = 1, max = 20, step = 1 }
              or nil,
          },
        },
        spacing = {
          type = "group",
          name = "",
          order = 4,
          inline = true,
          args = {
            xInterval = {
              type = "range",
              name = L["Horizontal spacing"],
              order = 1,
              width = 1.5,
              min = -10,
              max = 100,
              step = 1,
            },
            xIntervalSpacing = { type = "description", name = "", order = 1.01, width = 0.1 },
            yInterval = {
              type = "range",
              name = L["Vertical spacing"],
              order = 2,
              width = 1.5,
              min = -10,
              max = 100,
              step = 1,
            },
          },
        },
        note = Client.modern and {
          type = "description",
          name = L["Icons follow the native nameplate's opacity and scale."],
          order = 5,
          width = "full",
        } or nil,
        parentWorldFrame = not Client.modern and {
          type = "toggle",
          name = L["Always show icons with full opacity and size"],
          order = 5,
          width = "double",
        } or nil,
      },
    },
    sorting = {
      type = "group",
      name = L["Sorting"],
      order = 4,
      args = {
        method = Client.modern and {
          type = "group",
          name = "",
          order = 1,
          inline = true,
          args = {
            modernSortMethod = {
              type = "select",
              name = L["Sort within groups"],
              order = 1,
              width = "double",
              values = {
                Default = "Blizzard default",
                ExpirationOnly = "Expiration",
                Expiration = "Expiration + Blizzard priority",
                Name = "Name + Blizzard priority",
                NameOnly = "Name only",
                AuraInstanceIDOnly = "Aura application order",
                BigDefensive = "Big defensives",
                ImportantOnly = "Important first",
                UnitFrameDebuff = "Blizzard debuff priority",
              },
            },
          },
        } or nil,
        reverse = Client.modern
            and {
              type = "group",
              name = "",
              order = 2,
              inline = true,
              args = { modernSortReverse = { type = "toggle", name = L["Reverse sorting"], order = 2, width = 1.5 } },
            }
          or nil,
        groups = Client.modern and {
          type = "group",
          name = "",
          order = 3,
          inline = true,
          args = {
            modernGroupOrder = {
              type = "select",
              name = L["Group order"],
              order = 3,
              width = "double",
              values = {
                mine = "Mine first",
                listed = "Listed first",
                larger = "Larger first",
                default = "Default",
              },
            },
          },
        } or nil,
        enabled = not Client.modern and {
          type = "group",
          name = "",
          order = 1,
          inline = true,
          args = { disableSort = { type = "toggle", name = L["Disable sorting"], order = 1, width = 1.5 } },
        } or nil,
        priority1Row = not Client.modern and {
          type = "group",
          name = "",
          order = 2,
          inline = true,
          args = {
            priority1 = {
              type = "select",
              name = L["Priority 1"],
              order = 2,
              width = "double",
              values = priorities,
              get = function()
                return fPB.db.profile.sortMode[1]
              end,
              set = function(_, value)
                fPB.db.profile.sortMode[1] = value
                Options:Changed()
              end,
            },
            priority1Spacing = { type = "description", name = "", order = 2.01, width = 0.1 },
            reverse1 = {
              type = "toggle",
              name = L["Reverse priority 1"],
              order = 3,
              width = 1.5,
              get = function()
                return fPB.db.profile.sortMode[1.5]
              end,
              set = function(_, value)
                fPB.db.profile.sortMode[1.5] = value
                Options:Changed()
              end,
            },
          },
        } or nil,
        priority2Row = not Client.modern and {
          type = "group",
          name = "",
          order = 3,
          inline = true,
          args = {
            priority2 = {
              type = "select",
              name = L["Priority 2"],
              order = 4,
              width = "double",
              values = priorities,
              get = function()
                return fPB.db.profile.sortMode[2]
              end,
              set = function(_, value)
                fPB.db.profile.sortMode[2] = value
                Options:Changed()
              end,
            },
            priority2Spacing = { type = "description", name = "", order = 4.01, width = 0.1 },
            reverse2 = {
              type = "toggle",
              name = L["Reverse priority 2"],
              order = 5,
              width = 1.5,
              get = function()
                return fPB.db.profile.sortMode[2.5]
              end,
              set = function(_, value)
                fPB.db.profile.sortMode[2.5] = value
                Options:Changed()
              end,
            },
          },
        } or nil,
        priority3Row = not Client.modern and {
          type = "group",
          name = "",
          order = 4,
          inline = true,
          args = {
            priority3 = {
              type = "select",
              name = L["Priority 3"],
              order = 6,
              width = "double",
              values = priorities,
              get = function()
                return fPB.db.profile.sortMode[3]
              end,
              set = function(_, value)
                fPB.db.profile.sortMode[3] = value
                Options:Changed()
              end,
            },
            priority3Spacing = { type = "description", name = "", order = 6.01, width = 0.1 },
            reverse3 = {
              type = "toggle",
              name = L["Reverse priority 3"],
              order = 7,
              width = 1.5,
              get = function()
                return fPB.db.profile.sortMode[3.5]
              end,
              set = function(_, value)
                fPB.db.profile.sortMode[3.5] = value
                Options:Changed()
              end,
            },
          },
        } or nil,
        priority4Row = not Client.modern and {
          type = "group",
          name = "",
          order = 5,
          inline = true,
          args = {
            priority4 = {
              type = "select",
              name = L["Priority 4"],
              order = 8,
              width = "double",
              values = priorities,
              get = function()
                return fPB.db.profile.sortMode[4]
              end,
              set = function(_, value)
                fPB.db.profile.sortMode[4] = value
                Options:Changed()
              end,
            },
            priority4Spacing = { type = "description", name = "", order = 8.01, width = 0.1 },
            reverse4 = {
              type = "toggle",
              name = L["Reverse priority 4"],
              order = 9,
              width = 1.5,
              get = function()
                return fPB.db.profile.sortMode[4.5]
              end,
              set = function(_, value)
                fPB.db.profile.sortMode[4.5] = value
                Options:Changed()
              end,
            },
          },
        } or nil,
      },
    },
    spells = SpellOptions.page,
    blizzard = {
      type = "group",
      name = L["Blizzard"],
      order = 6,
      args = {
        distance = {
          type = "group",
          name = "",
          order = 1,
          inline = true,
          args = {
            nameplateMaxDistance = {
              type = "range",
              name = L["Nameplate visible distance"],
              order = 1,
              width = 1.5,
              min = 20,
              max = 100,
              step = 5,
              get = function()
                return fPB.db.profile.nameplateMaxDistance or tonumber(GetCVar("nameplateMaxDistance")) or 40
              end,
              set = function(_, value)
                fPB.db.profile.nameplateMaxDistance = value
                Blizzard:SetCVar("nameplateMaxDistance", value)
                Options:Refresh()
              end,
              disabled = function()
                return not Blizzard:CanSetCVar("nameplateMaxDistance")
              end,
            },
          },
        },
        resetDistanceRow = {
          type = "group",
          name = "",
          order = 2,
          inline = true,
          args = {
            resetDistance = {
              type = "execute",
              name = L["Reset distance to default"],
              order = 2,
              width = 1.5,
              func = function()
                fPB.db.profile.nameplateMaxDistance = false
                Blizzard:ResetCVar("nameplateMaxDistance")
                Options:Refresh()
              end,
              disabled = function()
                return not Blizzard:CanSetCVar("nameplateMaxDistance")
              end,
            },
          },
        },
        nameplateInset = {
          type = "toggle",
          name = L["Stops nameplates from clamping to the screen"],
          order = 3,
          width = "full",
          get = function()
            return GetCVar("nameplateOtherTopInset") == "-1" and GetCVar("nameplateOtherBottomInset") == "-1"
          end,
          set = function(_, value)
            if Blizzard:SetInsets(value) then
              fPB.db.profile.nameplateInset = value
              Options:Refresh()
            end
          end,
          disabled = function()
            return not Blizzard:CanSetInsets()
          end,
        },
        disableFriendlyDebuffs = {
          type = "toggle",
          name = L["Disable debuffs on friendly nameplates"],
          order = 4,
          width = "full",
          get = function()
            return GetCVar("nameplateShowDebuffsOnFriendly") == "0"
          end,
          set = function(_, value)
            fPB.db.profile.disableFriendlyDebuffs = value
            Blizzard:SetCVar("nameplateShowDebuffsOnFriendly", value and "0" or "1")
            Options:Refresh()
          end,
          disabled = function()
            return not Blizzard:CanSetCVar("nameplateShowDebuffsOnFriendly")
              or Client.modern and fPB.db.profile.hideBlizzardAuras
          end,
        },
        blizzardCountdown = {
          type = "toggle",
          name = L["Enable blizzard Countdown"],
          order = 5,
          width = "full",
          get = function()
            return GetCVar("countdownForCooldowns") == "1"
          end,
          set = function(_, value)
            fPB.db.profile.blizzardCountdown = value
            Blizzard:SetCVar("countdownForCooldowns", value and "1" or "0")
            Options:Refresh()
          end,
          disabled = function()
            return not Blizzard:CanSetCVar("countdownForCooldowns")
          end,
        },
        auraActions = Client.modern and {
          type = "group",
          name = L["Blizzard's aura icons"],
          order = 7,
          inline = true,
          args = {
            hideRow = {
              type = "group",
              name = "",
              order = 1,
              inline = true,
              args = {
                hide = {
                  type = "execute",
                  name = L["Hide Blizzard icons"],
                  order = 1,
                  width = 1.5,
                  func = function()
                    Blizzard:HideAuras(fPB.db.profile)
                    Options:Refresh()
                  end,
                  disabled = function()
                    return not Blizzard:CanHideAuras()
                  end,
                },
              },
            },
            restoreRow = {
              type = "group",
              name = "",
              order = 2,
              inline = true,
              args = {
                restore = {
                  type = "execute",
                  name = L["Restore previous values"],
                  order = 1,
                  width = 1.5,
                  func = function()
                    Blizzard:RestoreAuras(fPB.db.profile)
                    Options:Refresh()
                  end,
                  disabled = function()
                    return not Blizzard:CanRestoreAuras(fPB.db.profile)
                  end,
                },
              },
            },
          },
        } or nil,
        fixNames = not Client.modern
            and { type = "toggle", name = L["Fix nameplates without names"], order = 6, width = 1.5 }
          or nil,
        showSpellIDRow = not Client.modern
            and {
              type = "group",
              name = "",
              order = 7,
              inline = true,
              args = {
                showSpellID = { type = "toggle", name = L["Show spell ID in tooltips"], order = 1, width = 1.5 },
              },
            }
          or nil,
      },
    },
    profiles = ProfileOptions,
  },
}
