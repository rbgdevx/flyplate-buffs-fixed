local _, fPB = ...

local pairs = pairs
local InCombatLockdown = InCombatLockdown
local IsInInstance = IsInInstance
local WorldFrame = WorldFrame

local Client = fPB.Client
local PreviewScene = fPB.PreviewScene
local Runtime = fPB.Runtime

local NameplateTest = {}
fPB.NameplateTest = NameplateTest

local scenes = {}
local samples

local function animate(block, elapsed)
  PreviewScene:Animate(block.scene, elapsed)
end

local function draw(plate, scene)
  if not Client.modern then
    local parent = samples.profile.parentWorldFrame and WorldFrame or plate
    if scene.block:GetParent() ~= parent then
      scene.block:SetParent(parent)
    end
  end
  PreviewScene:Refresh(scene, samples)
  scene.block:SetScript("OnUpdate", samples.animate and animate or nil)
end

local function createScene(plate)
  local scene = PreviewScene:Create(nil, plate)
  scene.block.scene = scene
  if not Client.modern then
    scene.block:SetFrameStrata("HIGH")
  end
  return scene
end

local function showPlate(plate, visible)
  local scene = scenes[plate]
  if not visible then
    if scene then
      scene.block:Hide()
    end
    return
  end
  if scene and scene.block:IsShown() then
    return
  end
  if not scene then
    scene = createScene(plate)
    scenes[plate] = scene
  end
  draw(plate, scene)
  scene.block:Show()
end

function NameplateTest:Refresh(nextSamples)
  samples = nextSamples
  if not Runtime.testNameplate then
    Runtime.testNameplate = showPlate
    Runtime:RefreshUnits()
    return
  end
  for plate, scene in pairs(scenes) do
    if scene.block:IsShown() then
      draw(plate, scene)
    end
  end
end

local function stopSamples()
  if Runtime.testNameplate then
    Runtime.testNameplate = nil
    samples = nil
    for _, scene in pairs(scenes) do
      scene.block:Hide()
    end
    Runtime:RefreshUnits()
  end
end

function NameplateTest:IsDisabled()
  return self.inCombat or InCombatLockdown() or IsInInstance()
end

function NameplateTest:UpdateRestrictions(inCombat)
  self.inCombat = inCombat
  if IsInInstance() then
    self.requested = false
  end
  if not self.requested or inCombat then
    stopSamples()
  end
end

function NameplateTest:Toggle()
  if self:IsDisabled() then
    return
  end
  self.requested = not self.requested
  if not self.requested then
    stopSamples()
  end
end
