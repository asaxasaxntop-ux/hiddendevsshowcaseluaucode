-- vending machine script

local ClickDetector = script.Parent
local VendingMachineModel = script.Parent.Parent.Parent
local OutDrinkPart = VendingMachineModel:WaitForChild("OutDrinkPart")

local ServerStorage = game:GetService("ServerStorage")
local ToolStorage = ServerStorage:WaitForChild("ToolStorage")
local DrinksFolder = ToolStorage:WaitForChild("Drinks")

local playerCooldowns = {}
local COOLDOWN_TIME = 1.5

local function PlaySoundSafely(soundObject)
	if soundObject and soundObject:IsA("Sound") then
		soundObject:Play()
	end
end

ClickDetector.MouseClick:Connect(function(player)
	if playerCooldowns[player.UserId] then
		return
	end

	playerCooldowns[player.UserId] = true

	local clickSound = ClickDetector.Parent:FindFirstChild("ClickSound")
	PlaySoundSafely(clickSound)

	local drinks = DrinksFolder:GetChildren()
	if #drinks == 0 then
		playerCooldowns[player.UserId] = nil
		return
	end

	local randomIndex = math.random(1, #drinks)
	local selectedDrink = drinks[randomIndex]:Clone()
	selectedDrink.Parent = game.Workspace

	local handle = selectedDrink:FindFirstChild("Handle")
	if handle then
		handle.CFrame = OutDrinkPart.CFrame + Vector3.new(0, 1, 0)
	end

	local outSound = OutDrinkPart:FindFirstChild("OutDrinkSound")
	PlaySoundSafely(outSound)

	task.delay(COOLDOWN_TIME, function()
		playerCooldowns[player.UserId] = nil
	end)
end)

-- server script tool

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RemotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local DrinkRemote = RemotesFolder:WaitForChild("DrinkToolRemote")

local function PlaySoundSafely(soundObject)
	if soundObject and soundObject:IsA("Sound") then
		soundObject:Play()
	end
end

DrinkRemote.OnServerEvent:Connect(function(player, actionType, toolInstance)
	if not player.Character or not toolInstance or toolInstance.Parent ~= player.Character then
		return
	end

	local handle = toolInstance:FindFirstChild("Handle")
	if not handle then 
		return 
	end

	if actionType == "Open" then
		local openSound = handle:FindFirstChild("OpenSound")
		PlaySoundSafely(openSound)
	elseif actionType == "Drink" then
		local drinkSound = handle:FindFirstChild("DrinkSound")
		PlaySoundSafely(drinkSound)
	end
end)

-- client script tool (encluding anims and much more)

local Tool = script.Parent
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")

local LocalPlayer = Players.LocalPlayer
local Character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
local Humanoid = Character:WaitForChild("Humanoid")
local Animator = Humanoid:WaitForChild("Animator")

local AnimationsFolder = ReplicatedStorage:WaitForChild("Animations"):WaitForChild("Drink")
local DrinkRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DrinkToolRemote")

local FIRST_SOUND_ID = "rbxassetid://18878329614"
local SECOND_SOUND_ID = "rbxassetid://6811412938"
local SECOND_SOUND_DELAY = 1.3

local SoundFolder = Tool:FindFirstChild("Sounds") or Instance.new("Folder")
SoundFolder.Name = "Sounds"
SoundFolder.Parent = Tool

local firstSound = SoundFolder:FindFirstChild("DrinkSound1") or Instance.new("Sound")
firstSound.Name = "DrinkSound1"
firstSound.SoundId = FIRST_SOUND_ID
firstSound.Volume = 0.5
firstSound.Parent = SoundFolder

local secondSound = SoundFolder:FindFirstChild("DrinkSound2") or Instance.new("Sound")
secondSound.Name = "DrinkSound2"
secondSound.SoundId = SECOND_SOUND_ID
secondSound.Volume = 0.5
secondSound.Parent = SoundFolder

task.spawn(function()
	ContentProvider:PreloadAsync({firstSound, secondSound})
end)

local currentAnimations = {}
local isEnabled = false
local isEquipped = false
local isBusy = false

local function StopAllAnimations()
	for _, track in ipairs(currentAnimations) do
		if track and track.IsPlaying then
			track:Stop(0.15)
		end
	end
	table.clear(currentAnimations)
end

local function PlayIdleAnimation()
	if not isEquipped then return end

	local idleAnimation = AnimationsFolder:FindFirstChild("IdleCan")
	if not idleAnimation then return end

	local idleTrack = Animator:LoadAnimation(idleAnimation)
	idleTrack.Priority = Enum.AnimationPriority.Idle
	idleTrack.Looped = true

	table.insert(currentAnimations, idleTrack)
	idleTrack:Play(0.1)
end

Tool.Equipped:Connect(function()
	isEquipped = true
	isEnabled = false
	isBusy = false
	StopAllAnimations()

	local openAnimation = AnimationsFolder:FindFirstChild("OpenCan")
	if not openAnimation then return end

	local openTrack = Animator:LoadAnimation(openAnimation)
	openTrack.Priority = Enum.AnimationPriority.Action
	table.insert(currentAnimations, openTrack)
	openTrack:Play()

	openTrack.Ended:Connect(function()
		if isEquipped then
			isEnabled = true
			PlayIdleAnimation()
		end
	end)
end)

Tool.Unequipped:Connect(function()
	isEquipped = false
	isEnabled = false
	isBusy = false
	StopAllAnimations()

	firstSound:Stop()
	secondSound:Stop()
end)

Tool.Activated:Connect(function()
	if not isEnabled or isBusy then return end

	isEnabled = false
	isBusy = true
	StopAllAnimations()

	firstSound:Play()

	task.delay(SECOND_SOUND_DELAY, function()
		if isBusy and isEquipped then
			secondSound:Play()
		end
	end)

	local drinkAnimation = AnimationsFolder:FindFirstChild("DrinkCan")
	if not drinkAnimation then return end

	local drinkTrack = Animator:LoadAnimation(drinkAnimation)
	drinkTrack.Priority = Enum.AnimationPriority.Action
	table.insert(currentAnimations, drinkTrack)
	drinkTrack:Play()

	drinkTrack:GetMarkerReachedSignal("CanDrinkSound"):Connect(function()
		DrinkRemote:FireServer("Drink", Tool)
	end)

	drinkTrack.Ended:Connect(function()
		isBusy = false
		if isEquipped then
			isEnabled = true
			PlayIdleAnimation()
		end
	end)
end)
