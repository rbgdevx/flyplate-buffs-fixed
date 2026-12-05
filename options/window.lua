local addonName, fPB = ...

local hooksecurefunc = hooksecurefunc
local ipairs = ipairs
local InCombatLockdown = InCombatLockdown
local LibStub = LibStub

local config = fPB.AceConfig
local NameplateTest = fPB.NameplateTest
local Options = fPB.Options
local Preview = fPB.Preview
local SpellOptions = fPB.SpellOptions

local AceConfig = LibStub("AceConfig-3.0")
local AceConfigDialog = LibStub("AceConfigDialog-3.0")

local reopenAfterCombat = false
local blizzardPanel

local function updatePreviewButton()
  local window = AceConfigDialog.OpenFrames[addonName]
  if not window then
    return
  end
  for _, control in ipairs(window.children) do
    if control.type == "Button" then
      local path = control:GetUserDataTable().path
      if path and #path == 1 and (path[1] == "preview" or path[1] == "testNameplates") then
        control:SetText(config.args[path[1]].name())
      end
    end
  end
end

local function closeForCombat()
  local window = AceConfigDialog.OpenFrames[addonName]
  if window then
    reopenAfterCombat = true
    window:Hide()
  end
end

local function windowOpened(_, appName)
  if appName == addonName and InCombatLockdown() then
    closeForCombat()
  end
end

local function groupShown(_, appName, options, container, _, path)
  if appName ~= addonName then
    return
  end
  if #path == 0 then
    if InCombatLockdown() then
      return
    end
    if AceConfigDialog.OpenFrames[addonName] == container then
      Preview:Attach(container)
      updatePreviewButton()
    end
    return
  end
  local pageChanged = Options.selectedPage ~= path[1]
  Options.selectedPage = path[1]
  local selected
  if path[1] == "spells" then
    if #path == 1 then
      SpellOptions:BindInputs(container)
      if pageChanged then
        Preview:ContextChanged()
        updatePreviewButton()
      end
      return
    end
    selected = options.args.spells.args[path[2]].arg
  else
    SpellOptions:ClearInputFocus()
  end
  if Options.selectedSpell ~= selected or pageChanged then
    Options.selectedSpell = selected
    Preview:ContextChanged()
    updatePreviewButton()
  end
end

function Options:TogglePreview()
  if InCombatLockdown() then
    return
  end
  if NameplateTest.requested then
    NameplateTest:Toggle()
  end
  Preview:Toggle()
  updatePreviewButton()
end

function Options:RefreshDurationControls(info)
  local window = AceConfigDialog.OpenFrames[addonName]
  -- Ace refreshes the originating dialog on toggle and slider commit.
  -- The slider already displays its new value after a mouse wheel change.
  if info.uiType ~= "dialog" or (window and window:IsVisible() and blizzardPanel:IsVisible()) then
    Options:Refresh()
  end
end

function Options:Initialize(callback)
  Options:SetCallbacks(callback, function()
    Preview:Refresh()
  end)
  AceConfig:RegisterOptionsTable(addonName, config)
  AceConfigDialog:SetDefaultSize(addonName, 900, 650)
  local spellStatus = AceConfigDialog:GetStatusTable(addonName, { "spells" })
  spellStatus.groups = spellStatus.groups or { treewidth = 230 }
  blizzardPanel = AceConfigDialog:AddToBlizOptions(addonName, addonName)
  -- AceConfig tree clicks have no option-table callback; observe the displayed group.
  hooksecurefunc(AceConfigDialog, "FeedGroup", groupShown)
  hooksecurefunc(AceConfigDialog, "Open", windowOpened)
end

function Options:Open(page)
  if InCombatLockdown() then
    return
  end
  AceConfigDialog:Open(addonName)
  if
    page == "display"
    or page == "style"
    or page == "position"
    or page == "sorting"
    or page == "spells"
    or page == "blizzard"
    or page == "profiles"
  then
    AceConfigDialog:SelectGroup(addonName, page)
  end
end

function Options:UpdateCombatState()
  if InCombatLockdown() then
    closeForCombat()
  elseif reopenAfterCombat then
    reopenAfterCombat = false
    Options:Open(Options.selectedPage)
  end
end
