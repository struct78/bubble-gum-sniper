local BubbleTool = {}

local TOOL_NAMES = { "Handgun", "Sniper Rifle" }
local MUZZLE_NAMES = { "Muzzle", "MuzzleAttachment", "TipAttachment", "FirePoint", "GunMuzzle", "GunFirePoint" }

function BubbleTool.FindEquipped(character)
	if character then
		for _, name in ipairs(TOOL_NAMES) do
			local tool = character:FindFirstChild(name)
			if tool and tool:IsA("Tool") then return tool end
		end
	end
end

local function FindMarker(tool, name)
	local marker = tool:FindFirstChild(name, true)
	if marker and marker:IsA("Attachment") and marker.Parent:IsA("BasePart") then
		return marker.WorldCFrame
	end
	if marker and marker:IsA("BasePart") then
		return marker.CFrame
	end
end

function BubbleTool.GetMuzzle(tool)
	for _, name in ipairs(MUZZLE_NAMES) do
		local frame = FindMarker(tool, name)
		if frame then return frame end
	end
end

function BubbleTool.GetLaunchPose(tool, character)
	local muzzle = BubbleTool.GetMuzzle(tool)
	if muzzle then return muzzle.Position, muzzle.LookVector end

	local barrel = tool:FindFirstChild("Barrel", true)
	if not barrel or not barrel:IsA("BasePart") then
		barrel = tool:FindFirstChild("Handle")
	end
	if not barrel or not barrel:IsA("BasePart") then return end

	local root = character:FindFirstChild("HumanoidRootPart")
	local forward = root and root:IsA("BasePart") and root.CFrame.LookVector or barrel.CFrame.LookVector
	local localForward = barrel.CFrame:VectorToObjectSpace(forward)
	local halfSize = barrel.Size * 0.5
	-- Find where the forward ray from the part's center exits its bounds.
	local distance = math.min(
		localForward.X ~= 0 and halfSize.X / math.abs(localForward.X) or math.huge,
		localForward.Y ~= 0 and halfSize.Y / math.abs(localForward.Y) or math.huge,
		localForward.Z ~= 0 and halfSize.Z / math.abs(localForward.Z) or math.huge
	)
	return barrel.CFrame.Position + forward * distance, forward, true
end

function BubbleTool.GetSight(tool)
	return FindMarker(tool, "Sight")
end

return BubbleTool
