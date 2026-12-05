local Players = game:GetService("Players")

local HANDGUN_WAIT_SECONDS = 10

local function OnCharacterAdded(player, character)
	local humanoid = character:WaitForChild("Humanoid", HANDGUN_WAIT_SECONDS)
	local backpack = player:WaitForChild("Backpack", HANDGUN_WAIT_SECONDS)
	if not humanoid or not humanoid:IsA("Humanoid") or not backpack then
		warn("[Handgun] Cannot equip: character humanoid or backpack is missing")
		return
	end

	local handgun = backpack:WaitForChild("Handgun", HANDGUN_WAIT_SECONDS)
	if not handgun then
		if player.Character == character and not character:FindFirstChild("Handgun") then
			warn("[Handgun] StarterPack.Handgun was not found in the player's backpack")
		end
		return
	end
	local handle = handgun:FindFirstChild("Handle")
	if not handgun:IsA("Tool") or not handle or not handle:IsA("BasePart") then
		warn("[Handgun] StarterPack.Handgun must be a Tool with a Handle")
		return
	end

	if player.Character ~= character or humanoid.Health <= 0 or handgun.Parent ~= backpack then
		return
	end
	if character:FindFirstChildOfClass("Tool") then
		return
	end
	humanoid:EquipTool(handgun)
end

local function OnPlayerAdded(player)
	player.CharacterAdded:Connect(function(character)
		OnCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(OnCharacterAdded, player, player.Character)
	end
end

Players.PlayerAdded:Connect(OnPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	OnPlayerAdded(player)
end
