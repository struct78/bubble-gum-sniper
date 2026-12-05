--[[
	Physics engine for projectile simulation
	Handles gravity, wind, and trajectory calculations
]]

local PhysicsEngine = {}

local function FindDome()
	local assets = workspace:FindFirstChild("Assets")
	local dome = workspace:FindFirstChild("BubbleDome")
		or (assets and assets:FindFirstChild("BubbleDome", true))
	if dome and dome:IsA("UnionOperation") then return dome end
end

local function CastDome(dome, origin, displacement)
	if not dome or displacement.Magnitude == 0 then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { dome }
	local hit = workspace:Raycast(origin, displacement, params)
	if hit then return hit end
	-- The outside face can still be detectable when the union misses from inside.
	return workspace:Raycast(origin + displacement, displacement * -1, params)
end

-- ============================================================================
-- PROJECTILE SIMULATION
-- ============================================================================

function PhysicsEngine:SimulateProjectile(projectile, deltaTime, wind, gravity)
	if projectile.Stuck then return projectile end
	
	print("[Physics] Simulate dt:", deltaTime, "pos:", tostring(projectile.Position), "vel:", tostring(projectile.Velocity), "grav:", gravity)
	
	-- Apply forces
	local acceleration = Vector3.new(0, -gravity, 0)
	
	-- Add wind force
	local speed = math.max(projectile.Velocity.Magnitude, 0.001)
	local windForce = wind * (0.1 / speed) -- Scale wind by velocity
	acceleration = acceleration + windForce
	
	-- Update velocity
	projectile.Velocity = projectile.Velocity + (acceleration * deltaTime)
	
	-- Raycast from current position to next position to detect surface hits
	local step = projectile.Velocity * deltaTime
	if step.Magnitude < 0.01 then
		step = projectile.Velocity.Unit * 0.5 -- minimum step for raycast
	end
	local nextPosition = projectile.Position + step
	local traversed = { Origin = projectile.Position, Displacement = step, Time = time() }
	local dome = FindDome()
	local launchOrigin = projectile.LaunchOrigin
	projectile.LaunchOrigin = nil
	local raycastResult
	if launchOrigin then
		raycastResult = CastDome(dome, launchOrigin, projectile.Position - launchOrigin)
		if raycastResult then traversed.Origin = launchOrigin end
	end
	local raycastParams = RaycastParams.new()
	local excluded = {}
	if projectile.Instance then table.insert(excluded, projectile.Instance) end
	if projectile.ShooterCharacter then table.insert(excluded, projectile.ShooterCharacter) end
	raycastParams.FilterDescendantsInstances = excluded
	raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
	if not raycastResult then
		raycastResult = workspace:Raycast(projectile.Position, step, raycastParams)
		if raycastResult and raycastResult.Instance ~= dome and not raycastResult.Instance.CanCollide then
			raycastResult = nil
		end
		if not raycastResult or raycastResult.Instance ~= dome then
			local distance = raycastResult and (raycastResult.Position - projectile.Position).Magnitude
			local domeStep = distance and step.Unit * distance or step
			raycastResult = CastDome(dome, projectile.Position, domeStep) or raycastResult
		end
	end
	
	if raycastResult then
		traversed.Surface = raycastResult
		traversed.Displacement = raycastResult.Position - traversed.Origin
		-- Stick to surface
		projectile.Position = raycastResult.Position
		if projectile.Instance then
			projectile.Instance.Position = projectile.Position
		end
		
		local ProjectileModule = require(game:GetService("ServerScriptService").Server.gameplay.projectile)
		ProjectileModule:StickToSurface(projectile, raycastResult, raycastResult.Instance == dome)
		return projectile, traversed
	end
	
	-- Update position
	projectile.Position = nextPosition
	
	-- Apply position to anchored part (no physics velocity)
	if projectile.Instance then
		projectile.Instance.CFrame = CFrame.new(projectile.Position)
		projectile.Instance.Rotation = Vector3.new(0, 0, 0)
	end
	
	return projectile, traversed
end

-- ============================================================================
-- TRAJECTORY PREDICTION (for debug visualization)
-- ============================================================================

function PhysicsEngine:PredictTrajectory(startPosition, velocity, wind, gravity, maxTime)
	-- Returns array of positions along predicted path
	local trajectory = { startPosition }
	local currentVelocity = velocity
	local currentPosition = startPosition
	local timeStep = 0.05 -- 50ms steps
	
	for t = 0, maxTime, timeStep do
		-- Apply gravity
		currentVelocity = currentVelocity + Vector3.new(0, -gravity * timeStep, 0)
		
		-- Apply wind
		currentVelocity = currentVelocity + (wind * timeStep)
		
		-- Update position
		currentPosition = currentPosition + (currentVelocity * timeStep)
		table.insert(trajectory, currentPosition)
		
		-- Stop if projectile goes too far or too low
		if currentPosition.Y < -100 or currentPosition.Magnitude > 500 then
			break
		end
	end
	
	return trajectory
end

-- ============================================================================
-- DISTANCE & ANGLE CALCULATIONS
-- ============================================================================

function PhysicsEngine:CalculateDistanceToTarget(shooterPosition, targetPosition)
	return (targetPosition - shooterPosition).Magnitude
end

function PhysicsEngine:CalculateRequiredLeadTime(projectileVelocity, distance, targetVelocity)
	-- Calculates lead time if target is moving
	-- For MVP, targets are stationary, but formula is ready
	if projectileVelocity == 0 then return 0 end
	return distance / projectileVelocity
end

return PhysicsEngine
