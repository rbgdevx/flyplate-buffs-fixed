local _, fPB = ...

local tremove = table.remove
local ipairs = ipairs
local InCombatLockdown = InCombatLockdown

local Database = fPB.Database
local L = fPB.L
local Options = fPB.Options

local function profileOrder(info)
  local names = Database:GetProfiles()
  if info[#info] ~= "choose" then
    for index, name in ipairs(names) do
      if name == Database:GetCurrentProfile() then
        tremove(names, index)
        break
      end
    end
  end
  return names
end

local function profileValues(info)
  local values = {}
  for _, name in ipairs(profileOrder(info)) do
    values[name] = name
  end
  return values
end

fPB.ProfileOptions = {
  type = "group",
  name = L["Profiles"],
  order = 7,
  args = {
    chooseHeading = { type = "header", name = L["Profiles"], order = 1 },
    chooseDescription = {
      type = "description",
      name = L["Share aura settings and spell rules between characters. Each character remembers its selected profile."],
      order = 2,
      width = "full",
    },
    chooseRow = {
      type = "group",
      name = "",
      order = 3,
      inline = true,
      args = {
        choose = {
          type = "select",
          name = L["Current profile"],
          order = 2,
          width = "double",
          values = profileValues,
          sorting = profileOrder,
          get = function()
            return Database:GetCurrentProfile()
          end,
          set = function(_, name)
            Database:SetProfile(name)
          end,
        },
      },
    },
    newHeading = { type = "header", name = L["New profile"], order = 4 },
    newDescription = {
      type = "description",
      name = L["New profiles start with the default aura settings and spell list."],
      order = 5,
      width = "full",
    },
    newRow = {
      type = "group",
      name = "",
      order = 6,
      inline = true,
      args = {
        new = {
          type = "input",
          name = L["Profile name"],
          order = 3,
          width = "double",

          get = false,
          set = function(_, name)
            Database:SetProfile(name)
          end,
          validate = function(_, name)
            return Database:IsValidProfileName(name) or L["Enter a profile name between 1 and 50 characters."]
          end,
        },
      },
    },
    copyHeading = { type = "header", name = L["Copy settings"], order = 7 },
    copyDescription = {
      type = "description",
      name = L["Replace the current profile with a copy of another."],
      order = 8,
      width = "full",
    },
    copyRow = {
      type = "group",
      name = "",
      order = 9,
      inline = true,
      args = {
        copy = {
          type = "select",
          name = L["Copy from"],
          order = 4,
          width = "double",
          values = profileValues,
          sorting = profileOrder,
          get = false,
          set = function(_, name)
            Database:CopyProfile(name)
          end,
          disabled = function()
            return InCombatLockdown() or #Database:GetProfiles() < 2
          end,
        },
      },
    },
    resetHeading = { type = "header", name = L["Reset profile"], order = 10 },
    resetDescription = {
      type = "description",
      name = L["Restore this profile's default aura settings and spell list."],
      order = 11,
      width = "full",
    },
    resetRow = {
      type = "group",
      name = "",
      order = 12,
      inline = true,
      args = {
        reset = {
          type = "execute",
          name = L["Reset current profile"],
          order = 5,
          width = "double",
          confirm = true,
          confirmText = L["Reset the current profile to its defaults?"],
          func = function()
            Database:ResetProfile()
          end,
        },
      },
    },
    deleteHeading = { type = "header", name = L["Delete profile"], order = 13 },
    deleteDescription = {
      type = "description",
      name = L["Delete a profile you are not currently using."],
      order = 14,
      width = "full",
    },
    deleteRow = {
      type = "group",
      name = "",
      order = 15,
      inline = true,
      args = {
        delete = {
          type = "select",
          name = L["Delete profile"],
          order = 6,
          width = "double",
          values = profileValues,
          sorting = profileOrder,
          get = false,
          set = function(_, name)
            Database:DeleteProfile(name)
            Options:Refresh()
          end,
          disabled = function()
            return InCombatLockdown() or #Database:GetProfiles() < 2
          end,
          confirm = true,
          confirmText = L["Delete the selected profile?"],
        },
      },
    },
  },
}
