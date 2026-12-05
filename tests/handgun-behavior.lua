-- Run with Lua 5.2+ from the repository root.
local vector = {}
local vectorMeta = {
	__mul = function(v, n) return vector.new(v.X * n, v.Y * n, v.Z * n) end,
}
function vector.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, vectorMeta)
end

local frame = {}
local frameMeta = {}
function frame.new(x, y, z)
	local position = type(x) == "table" and x or vector.new(x, y, z)
	return setmetatable({ Position = position }, frameMeta)
end
function frame.Angles()
	return frame.new()
end
function frameMeta.__mul(a, b)
	return frame.new(a.Position.X + b.Position.X, a.Position.Y + b.Position.Y, a.Position.Z + b.Position.Z)
end
function frameMeta.__index(self, key)
	if key == "Rotation" then return frame.new() end
	if key == "Inverse" then
		return function() return frame.new(-self.Position.X, -self.Position.Y, -self.Position.Z) end
	end
	if key == "ToObjectSpace" then
		return function(_, other) return self:Inverse() * other end
	end
end

local clonedParts = {}
local function instance(class, name)
	local object = { ClassName = class, Name = name, Children = {} }
	function object:IsA(typeName)
		return self.ClassName == typeName or (typeName == "BasePart" and self.ClassName == "Part")
	end
	function object:FindFirstChild(childName, recursive)
		for _, child in ipairs(self.Children) do
			if child.Name == childName then return child end
		end
		if recursive then
			for _, child in ipairs(self.Children) do
				local match = child:FindFirstChild(childName, true)
				if match then return match end
			end
		end
	end
	function object:GetDescendants()
		local descendants = {}
		local function visit(parent)
			for _, child in ipairs(parent.Children) do
				table.insert(descendants, child)
				visit(child)
			end
		end
		visit(self)
		return descendants
	end
	function object:Clone()
		local copy = instance(self.ClassName, self.Name)
		copy.Size = self.Size
		copy.CFrame = self.CFrame
		copy.LocalTransparencyModifier = self.LocalTransparencyModifier
		table.insert(clonedParts, copy)
		return copy
	end
	function object:Destroy()
		self.Destroyed = true
		self.Parent = nil
	end
	function object:ScaleTo(scale)
		self.Scale = scale
	end
	function object:GetFullName()
		return self.Name
	end
	return object
end

local function add(parent, child)
	table.insert(parent.Children, child)
	child.Parent = parent
	return child
end

local cameraConstants = { Camera = { FOV = 80, ScopeZoomLevels = { 1, 2, 4, 8 } } }
local bubbleTool = dofile("src/shared/bubble-tool.lua")
local shared = { WaitForChild = function(_, name) return name end }
local replicatedStorage = { WaitForChild = function() return shared end }
local warnings, models = {}, {}
local environment = setmetatable({
	Vector3 = vector,
	CFrame = frame,
	game = { GetService = function() return replicatedStorage end },
	require = function(name)
		if name == "bubble-tool" then return bubbleTool end
		assert(name == "constants")
		return cameraConstants
	end,
	warn = function(message) table.insert(warnings, message) end,
	Instance = { new = function(class)
		local model = instance(class, class)
		table.insert(models, model)
		return model
	end },
}, { __index = _G })
local view = assert(loadfile("src/client/camera/handgun-view.lua", "t", environment))()

local character = instance("Model", "Character")
local hand = add(character, instance("Part", "RightHand"))
hand.Size = vector.new(1, 1, 1)
hand.CFrame = frame.new()
hand.LocalTransparencyModifier = 1
local tool = add(character, instance("Tool", "Handgun"))
tool.Grip = frame.new()
local handle = add(tool, instance("Part", "Handle"))
handle.CFrame = frame.new(10, 0, 0)
handle.LocalTransparencyModifier = 1
local barrel = add(tool, instance("Part", "Barrel"))
barrel.CFrame = frame.new(10, 0, -1)
barrel.LocalTransparencyModifier = 1
local camera = { CFrame = frame.new(), FieldOfView = 40 }

view:Update(character, camera, true)
assert(#models == 1 and models[1].Parent == camera, "equipped handgun creates a first-person model")
local model = models[1]
assert(#clonedParts == 3 and clonedParts[2].LocalTransparencyModifier == 0, "local hand and gun remain visible")
assert(clonedParts[2].CFrame.Position.Z ~= handle.CFrame.Position.Z, "gun is positioned relative to the camera")
assert(model.Scale == 1, "reference zoom keeps the original gun size")
camera.FieldOfView = 10
view:Update(character, camera, true)
assert(model.Scale < 1 and model.Scale > 0, "higher zoom keeps the handgun in view")
local replacementCamera = { CFrame = frame.new(2, 0, 0), FieldOfView = 10 }
view:Update(character, replacementCamera, true)
assert(model.Parent == replacementCamera and #models == 1, "camera replacement reuses the view")
assert(clonedParts[2].CFrame.Position.X > 2, "gun follows the replacement camera")
view:Update(character, replacementCamera, false)
assert(model.Destroyed, "third person removes the local view")
view:Update(character, camera, true)
assert(#models == 2, "returning to first person recreates the view")
character.Children = { hand }
view:Update(character, camera, true)
assert(models[2].Destroyed, "unequipping removes the local view")

local broken = add(character, instance("Tool", "Handgun"))
view:Update(character, camera, true)
view:Update(character, camera, true)
assert(#warnings == 1, "missing handle warns once rather than every frame")
assert(not broken.Destroyed, "invalid tool is left untouched")
print("PASS handgun first-person lifecycle")

character.Children = { hand }
local rifle = add(character, instance("Tool", "Sniper Rifle"))
rifle.Grip = frame.new()
local rifleHandle = add(rifle, instance("Part", "Handle"))
rifleHandle.CFrame = frame.new(10, 0, 0)
local muzzle = add(rifleHandle, instance("Attachment", "TipAttachment"))
muzzle.WorldCFrame = frame.new(10, 0, -3)
local sight = add(rifleHandle, instance("Attachment", "Sight"))
sight.WorldCFrame = frame.new(10, 0.25, 0)
assert(bubbleTool.FindEquipped(character) == rifle and bubbleTool.GetMuzzle(rifle) == muzzle.WorldCFrame,
	"equipped rifle uses its nested muzzle rather than its handle")
camera.FieldOfView = 40
view:Update(character, camera, true)
local rifleModel = models[#models]
local rifleCopy = clonedParts[#clonedParts]
assert(rifleCopy.CFrame.Position.X == 0 and rifleCopy.CFrame.Position.Y == -0.25,
	"rifle scope aligns to the camera instead of the hand offset")
character.Children = { hand, tool }
view:Update(character, camera, true)
assert(rifleModel.Destroyed and models[#models].Parent == camera, "hotbar switch replaces the rifle view")
print("PASS rifle muzzle and sight alignment")

local function signal()
	local listeners = {}
	return {
		Connect = function(_, callback) table.insert(listeners, callback) end,
		Fire = function(_, ...)
			for _, callback in ipairs(listeners) do callback(...) end
		end,
	}
end

local playerAdded = signal()
local players = { PlayerAdded = playerAdded, GetPlayers = function() return {} end }
local serverWarnings = {}
local serverEnvironment = setmetatable({
	game = { GetService = function() return players end },
	warn = function(message) table.insert(serverWarnings, message) end,
	task = { spawn = function(callback, ...) callback(...) end },
}, { __index = _G })
assert(loadfile("src/server/handgun-equip.server.lua", "t", serverEnvironment))()

local player = instance("Player", "Player")
player.CharacterAdded = signal()
local backpack = add(player, instance("Backpack", "Backpack"))
local gun = add(backpack, instance("Tool", "Handgun"))
add(gun, instance("Part", "Handle"))
local avatar = instance("Model", "Character")
local humanoid = add(avatar, instance("Humanoid", "Humanoid"))
humanoid.Health = 100
function humanoid:EquipTool(equipped) self.Equipped = equipped end
function player:WaitForChild(name) return self:FindFirstChild(name) end
function backpack:WaitForChild(name) return self:FindFirstChild(name) end
function avatar:WaitForChild(name) return self:FindFirstChild(name) end
function avatar:FindFirstChildOfClass(class)
	for _, child in ipairs(self.Children) do
		if child:IsA(class) then return child end
	end
end
playerAdded:Fire(player)
player.Character = avatar
player.CharacterAdded:Fire(avatar)
assert(humanoid.Equipped == gun, "server equips the starter handgun")
humanoid.Equipped = nil
local otherTool = add(avatar, instance("Tool", "OtherTool"))
player.CharacterAdded:Fire(avatar)
assert(humanoid.Equipped == nil, "server does not replace an already equipped tool")
otherTool.ClassName = "Part"
gun.Children = {}
player.CharacterAdded:Fire(avatar)
assert(#serverWarnings == 1 and humanoid.Equipped == nil, "invalid handgun is not equipped")
print("PASS handgun spawn equip")
