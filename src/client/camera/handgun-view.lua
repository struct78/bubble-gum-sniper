local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("constants"))
local BubbleTool = require(Shared:WaitForChild("bubble-tool"))

local HandgunView = {}

local HAND_POSITION = Vector3.new(0.45, -0.4, -1.7)
local HAND_ROTATION = CFrame.Angles(math.pi / 2, 0, 0)
local SIGHT_DEPTH = -0.75
local MUZZLE_DEPTH = -2.4
local REFERENCE_FOV = Constants.Camera.FOV / Constants.Camera.ScopeZoomLevels[2]

local viewModel
local equippedTool
local sourceHand
local sourceHandle
local copies = {}
local warnedTool
local currentScale

local function Clear()
	if viewModel then
		viewModel:Destroy()
	end
	viewModel = nil
	equippedTool = nil
	sourceHand = nil
	sourceHandle = nil
	copies = {}
	currentScale = nil
end

local function ScaleCFrame(frame, scale)
	return CFrame.new(frame.Position * scale) * frame.Rotation
end

local function CopyPart(part, parent)
	local copy = part:Clone()
	if not copy then
		warn("[HandgunView] Cannot clone", part:GetFullName())
		return nil
	end

	for _, descendant in ipairs(copy:GetDescendants()) do
		if descendant:IsA("BasePart") or descendant:IsA("JointInstance")
			or descendant:IsA("Constraint") or descendant:IsA("LuaSourceContainer")
			or descendant:IsA("Sound") or descendant:IsA("ParticleEmitter")
			or descendant:IsA("Trail") or descendant:IsA("Beam") then
			descendant:Destroy()
		end
	end

	copy.Anchored = true
	copy.CanCollide = false
	copy.CanTouch = false
	copy.CanQuery = false
	copy.LocalTransparencyModifier = 0
	copy.Parent = parent
	return copy
end

local function Create(tool, hand, handle, camera)
	viewModel = Instance.new("Model")
	viewModel.Name = "HandgunView"
	viewModel.Parent = camera
	equippedTool = tool
	sourceHand = hand
	sourceHandle = handle

	local handCopy = CopyPart(hand, viewModel)
	if handCopy then
		table.insert(copies, { Source = hand, Copy = handCopy, IsHand = true })
	end
	for _, part in ipairs(tool:GetDescendants()) do
		if part:IsA("BasePart") then
			local copy = CopyPart(part, viewModel)
			if copy then
				table.insert(copies, { Source = part, Copy = copy })
			end
		end
	end
end

function HandgunView:Update(character, camera, isFirstPerson)
	local tool = isFirstPerson and camera and BubbleTool.FindEquipped(character)
	if not tool then
		Clear()
		warnedTool = nil
		return
	end

	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	local handle = tool:FindFirstChild("Handle")
	if not hand or not hand:IsA("BasePart") or not handle or not handle:IsA("BasePart") then
		Clear()
		if warnedTool ~= tool then
			warn("[HandgunView]", tool.Name, "needs a Handle and the character needs a right hand or arm")
			warnedTool = tool
		end
		return
	end
	warnedTool = nil

	if tool ~= equippedTool or hand ~= sourceHand or handle ~= sourceHandle then
		Clear()
		Create(tool, hand, handle, camera)
	end
	viewModel.Parent = camera

	local scale = math.tan(math.rad(camera.FieldOfView) / 2) / math.tan(math.rad(REFERENCE_FOV) / 2)
	if scale ~= currentScale then
		viewModel:ScaleTo(scale)
		currentScale = scale
	end
	local handOffset = Vector3.new(HAND_POSITION.X * scale, HAND_POSITION.Y * scale, HAND_POSITION.Z)
	local handCFrame = camera.CFrame * CFrame.new(handOffset) * HAND_ROTATION
	local grip = hand:FindFirstChild("RightGrip")
	local handleFromHand
	if grip and grip:IsA("JointInstance") then
		handleFromHand = ScaleCFrame(grip.C0 * grip.C1:Inverse(), scale)
	else
		local attachment = hand:FindFirstChild("RightGripAttachment")
		local handGrip = attachment and attachment:IsA("Attachment") and attachment.CFrame
			or CFrame.new(0, -hand.Size.Y / 2, 0)
		handleFromHand = ScaleCFrame(handGrip * tool.Grip:Inverse(), scale)
	end

	local handleCFrame = handCFrame * handleFromHand
	local muzzle = BubbleTool.GetMuzzle(tool)
	if muzzle then
		local sight = BubbleTool.GetSight(tool)
		local aimFrame = sight or muzzle
		local aimOffset = sight and CFrame.new(0, 0, SIGHT_DEPTH)
			or CFrame.new(0, -0.15 * scale, MUZZLE_DEPTH)
		local aimFromHandle = ScaleCFrame(handle.CFrame:ToObjectSpace(aimFrame), scale)
		handleCFrame = camera.CFrame * aimOffset * aimFromHandle:Inverse()
		handCFrame = handleCFrame * handleFromHand:Inverse()
	end

	for _, entry in ipairs(copies) do
		if entry.IsHand then
			entry.Copy.CFrame = handCFrame
		else
			entry.Copy.CFrame = handleCFrame * ScaleCFrame(handle.CFrame:ToObjectSpace(entry.Source.CFrame), scale)
		end
	end
end

function HandgunView:Clear()
	Clear()
end

return HandgunView
