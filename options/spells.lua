local addonName, fPB = ...

local pairs = pairs
local ipairs = ipairs
local tonumber = tonumber
local tostring = tostring
local type = type
local LibStub = LibStub
local GetSpellTexture = C_Spell.GetSpellTexture

local Client = fPB.Client
local InputPlaceholder = fPB.InputPlaceholder
local L = fPB.L
local Options = fPB.Options
local SpellRanks = fPB.SpellRanks
local SpellRules = fPB.SpellRules
local SpellSearch = fPB.SpellSearch

local SpellOptions = { query = "", input = "" }
fPB.SpellOptions = SpellOptions

local AceConfigDialog = LibStub("AceConfigDialog-3.0")
local focusedInput, inputCursor

local function groupKey(key)
  return type(key) .. ":" .. tostring(key)
end

local function ruleKey(info)
  local group = info.options.args.spells.args[info[2]]
  return group and group.arg
end

local function spellRule(info)
  local key = ruleKey(info)
  return not fPB.db.profile.ignoredDefaultSpells[key] and fPB.db.profile.Spells[key] or nil
end

local function getRule(info)
  local rule = spellRule(info)
  return rule and rule[info[#info]]
end

local function setRule(info, value)
  local rule = spellRule(info)
  if rule then
    rule[info[#info]] = value
    Options:Changed()
  end
end

local function setSearch(_, value)
  if SpellOptions.query == value then
    return
  end
  SpellOptions.query = value
  SpellOptions:RefreshList()
  Options.selectedSpell = nil
  Options:Refresh()
end

local function selectSpell(key)
  SpellOptions:RefreshList()
  Options.selectedSpell = key
  AceConfigDialog:SelectGroup(addonName, "spells", groupKey(key))
end

local function addSpell(_, value)
  focusedInput = nil
  SpellOptions.input = value
  local id, err = SpellRules:Add(fPB.db.profile, value)
  SpellOptions.error = err
  if id then
    SpellOptions.input, SpellOptions.query = "", ""
    selectSpell(id)
    Options:Changed()
  else
    Options:Refresh()
  end
end

local function rememberFocus(widget, key)
  if widget.editbox:HasFocus() then
    focusedInput, inputCursor = key, widget.editbox:GetCursorPosition()
  end
end

local function searchChanged(widget, _, value)
  rememberFocus(widget, "search")
  setSearch(nil, value)
end

local function inputChanged(widget, _, value)
  SpellOptions.input = value
  if value == "" and SpellOptions.error then
    SpellOptions.error = nil
    rememberFocus(widget, "input")
    Options:Refresh()
  end
end

local function spellLabel(info)
  local rule = spellRule(info)
  local name = rule.name or tostring(ruleKey(info))
  local color = "|cFFFFFF00"
  if rule.show == 1 then
    color = "|cFF00FF00"
  elseif rule.show == 3 then
    color = "|cFFFF0000"
  end
  return color .. name .. "|r"
end

local function spellIcon(info)
  local rule = spellRule(info)
  return GetSpellTexture(tonumber(rule.spellID or ruleKey(info)) or 0)
end

local editor = {
  visibility = {
    type = "group",
    name = "",
    order = 1,
    inline = true,
    args = {
      show = {
        type = "select",
        name = L["Show"],
        order = 1,
        width = 1.5,
        values = { L["Always"], L["Only mine"], L["Never"], L["On ally only"], L["On enemy only"] },
      },
      showSpacing = { type = "description", name = "", order = 1.01, width = 0.1 },
      scale = {
        type = "range",
        name = L["Icon scale"],
        order = 2,
        width = 1.5,
        min = 0.1,
        max = 5,
        step = 0.05,
        desc = L["Overrides category and My auras Scale."],
        get = function(info)
          local rule = spellRule(info)
          return rule and rule.scale or 1
        end,
      },
    },
  },
  fonts = {
    type = "group",
    name = "",
    order = 2,
    inline = true,
    args = {
      stackSize = { type = "range", name = L["Stack font size"], order = 3, width = 1.5, min = 6, max = 40, step = 1 },
      stackSizeSpacing = { type = "description", name = "", order = 3.01, width = 0.1 },
      durationSize = {
        type = "range",
        name = L["Duration font size"],
        order = 4,
        width = 1.5,
        min = 6,
        max = 40,
        step = 1,
      },
    },
  },
  identity = {
    type = "group",
    name = "",
    order = 3,
    inline = true,
    args = {
      spellID = {
        type = "input",
        name = L["Spell ID"],
        order = 5,
        width = 1.5,
        get = function(info)
          local rule = spellRule(info)
          return rule and tostring(rule.spellID or ruleKey(info)) or ""
        end,
        set = function(info, value)
          if not spellRule(info) then
            return
          end
          local id, err = SpellRules:Replace(fPB.db.profile, ruleKey(info), value)
          SpellOptions.error = err
          if id then
            SpellOptions.query = ""
            selectSpell(id)
            Options:Changed()
          else
            Options:Refresh()
          end
        end,
      },
      spellIDSpacing = (SpellRanks.available or not Client.modern)
          and { type = "description", name = "", order = 5.01, width = 0.1 }
        or nil,
      allRanks = SpellRanks.available and {
        type = "toggle",
        name = L["Include all ranks"],
        order = 6,
        width = 1.5,
        get = function(info)
          local rule = spellRule(info)
          return rule and not rule.checkID and rule.allRanks ~= false or false
        end,
        set = function(info, value)
          local rule = spellRule(info)
          if rule then
            rule.allRanks, rule.checkID = value, not value
            Options:Changed()
          end
        end,
      } or nil,
      checkID = not SpellRanks.available and not Client.modern and {
        type = "toggle",
        name = L["Check spell ID"],
        order = 6,
        width = 1.5,
        disabled = function(info)
          local rule = spellRule(info)
          return not rule or not tonumber(rule.spellID or ruleKey(info))
        end,
      } or nil,
    },
  },
  filter = Client.modern
      and {
        type = "group",
        name = "",
        order = 4,
        inline = true,
        args = {
          respectDispelTypeFilter = { type = "toggle", name = L["Respect dispel type filter"], order = 7, width = 1.5 },
        },
      }
    or nil,
  note = Client.modern
      and {
        type = "description",
        name = L["Spell rules apply to enemy debuffs and friendly buffs. Use the applied aura's ID when it differs from the casting spell."],
        order = 8,
        width = "full",
      }
    or nil,
  remove = {
    type = "execute",
    name = L["Remove spell"],
    order = 8,
    confirm = true,
    func = function(info)
      if spellRule(info) then
        SpellRules:Remove(fPB.db.profile, ruleKey(info))
        SpellOptions:RefreshList()
        Options.selectedSpell = nil
        Options:Changed()
      end
    end,
  },
}

SpellOptions.page = {
  type = "group",
  name = L["Spells"],
  order = 5,
  childGroups = "tree",
  args = {
    input = {
      type = "input",
      name = "",
      desc = L["Add by spell name or ID"],
      order = 2,
      width = 1.5,
      get = function()
        return SpellOptions.input
      end,
      set = addSpell,
    },
    search = {
      type = "input",
      name = "",
      desc = L["Search spells by name or ID"],
      order = 1,
      width = 1.5,
      get = function()
        return SpellOptions.query
      end,
      set = setSearch,
    },
    add = {
      type = "execute",
      name = L["Add"],
      order = 3,
      width = "half",
      func = function()
        addSpell(nil, SpellOptions.input)
      end,
    },

    searchSpacing = { type = "description", name = "", width = 0.1, order = 1.5 },
    inputSpacing = { type = "description", name = "", width = 0.1, order = 2.5 },
    error = {
      type = "description",
      name = function()
        return L[SpellOptions.error or ""]
      end,
      hidden = function()
        return not SpellOptions.error
      end,
      order = 4,
      width = "full",
    },
  },
}

function SpellOptions:RefreshList()
  local args = SpellOptions.page.args
  for key, option in pairs(args) do
    if option.type == "group" then
      args[key] = nil
    end
  end
  local keys = SpellSearch:List(fPB.db.profile, SpellOptions.query)
  for index, key in ipairs(keys) do
    args[groupKey(key)] = {
      type = "group",
      name = spellLabel,
      icon = spellIcon,
      order = index + 10,
      arg = key,
      get = getRule,
      set = setRule,
      args = editor,
    }
  end
  args.empty = #keys == 0 and { type = "description", name = L["No matching spells."], order = 5, width = "full" }
    or nil
end

function SpellOptions:ClearInputFocus()
  focusedInput = nil
end

function SpellOptions:BindInputs(container)
  for _, widget in ipairs(container.children or {}) do
    if widget.type == "EditBox" then
      local path = widget:GetUserDataTable().path
      local key = path[#path]
      if key == "input" or key == "search" then
        widget:DisableButton(true)
        InputPlaceholder:Attach(
          widget,
          L[key == "input" and "Add by spell name or ID" or "Search spells by name or ID"]
        )
        widget:SetCallback("OnTextChanged", key == "input" and inputChanged or searchChanged)
        if focusedInput == key then
          focusedInput = nil
          widget:SetFocus()
          widget.editbox:SetCursorPosition(inputCursor)
        end
      end
    end
  end
end
