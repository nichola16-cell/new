-- DungeonService.lua
-- Strict 2-second turn-based combat loop.
-- NEW: Healers heal party each turn. Assassins always attack first.
-- Stats:
--   Player HP    = base 100 + (HP attribute * 10) + sum(armor.hpBonus)
--   Player ATK   = Attack attribute + weapon.attackBonus
--   Player DEF   = Defense attribute + sum(armor.defenseBonus)
-- Leaderboard: updates "TopFloor" OrderedDataStore on floor complete.

local Players            = game:GetService("Players")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local DataStoreService   = game:GetService("DataStoreService")

local Dungeon    = require(ReplicatedStorage.Modules.Dungeon)
local Loot       = require(ReplicatedStorage.Modules.Loot)
local XP         = require(ReplicatedStorage.Modules.XP)
local Party      = require(ReplicatedStorage.Modules.Party)
local NPC        = require(ReplicatedStorage.Modules.NPC)
local Combat     = require(ReplicatedStorage.Modules.Combat)
local Inventory  = require(ReplicatedStorage.Modules.Inventory)
local Attributes = require(ReplicatedStorage.Modules.Attributes)

local Remotes         = ReplicatedStorage:WaitForChild("Remotes")
local FloorStartRE    = Remotes:WaitForChild("FloorStart")
local FloorCompleteRE = Remotes:WaitForChild("FloorComplete")
local PlayerDeathRE   = Remotes:WaitForChild("PlayerDied")
local PauseRE         = Remotes:WaitForChild("PauseGame")
local ResumeRE        = Remotes:WaitForChild("ResumeGame")
local LootDropRE      = Remotes:WaitForChild("LootDrop")
local GainXPRE        = Remotes:WaitForChild("GainXP")
local CombatResultRE  = Remotes:WaitForChild("CombatResult")
local MonsterDiedRE   = Remotes:WaitForChild("MonsterDied")
local PartySync       = Remotes:WaitForChild("PartySync")
local UpdateGoldRE    = Remotes:WaitForChild("UpdateGold")
local FloorHistoryRE  = Remotes:WaitForChild("FloorHistory")
local HealEventRE     = Remotes:WaitForChild("HealEvent")  -- NEW

local DataService = require(ServerScriptService.Systems.DataService)

local topFloorStore = DataStoreService:GetOrderedDataStore("TopFloor_v1")

local DungeonService = {}
local floorStates    = {}

-- ============================================================
-- LEADERBOARD
-- ============================================================
local function UpdateLeaderboard(player, floorReached)
	pcall(function()
		local key = tostring(player.UserId)
		local current = topFloorStore:GetAsync(key) or 0
		if floorReached > current then
			topFloorStore:SetAsync(key, floorReached)
		end
	end)
end

function DungeonService.GetTopFloors(count)
	count = math.clamp(count or 100, 1, 1000)
	local ok, pages = pcall(function()
		return topFloorStore:GetSortedAsync(false, count)
	end)
	if not ok then return {} end

	local results = {}
	local page = pages:GetCurrentPage()
	for rank, entry in ipairs(page) do
		table.insert(results, {
			rank   = rank,
			userId = entry.key,
			floor  = entry.value,
		})
	end
	return results
end

-- ============================================================
-- PLAYER STAT HELPER
-- ============================================================
local function GetPlayerStats(data)
	local invData       = Inventory.Deserialize(data.inventory)
	local weapon        = Inventory.GetEquippedWeapon(invData)
	local attrStats     = Attributes.GetTotalStats(data.attributes)
	local equippedArmor = Inventory.GetEquippedArmor(invData)

	local totalAttack = attrStats.Attack or 0
	if weapon and weapon.attackBonus and weapon.attackBonus > 0 then
		totalAttack = totalAttack + weapon.attackBonus
	end

	local totalHP = math.max(100, attrStats.HP or 100)
	if equippedArmor then
		for _, armor in pairs(equippedArmor) do
			if armor then totalHP = totalHP + (armor.hpBonus or 0) end
		end
	end
	totalHP = totalHP + (data.sacrificedHP or 0)

	local totalDefense = attrStats.Defense or 0
	if equippedArmor then
		for _, armor in pairs(equippedArmor) do
			if armor then totalDefense = totalDefense + (armor.defenseBonus or 0) end
		end
	end

	return {
		attack        = totalAttack,
		hp            = totalHP,
		defense       = totalDefense,
		weapon        = weapon,
		equippedArmor = equippedArmor,
		attributes    = attrStats,
	}
end

-- ============================================================
-- HEALER: process heals for all living party members + player
-- Called once per combat round after all attacks
-- ============================================================
local function ProcessHealers(player, state, partyData)
	for _, npc in ipairs(partyData.members) do
		if NPC.IsHealer(npc) and (npc.currentHP or 0) > 0 then
			-- Heal each living party member
			for _, target in ipairs(partyData.members) do
				if (target.currentHP or 0) > 0 and target.currentHP < target.maxHP then
					local healAmt = NPC.GetHealAmount(npc, target.maxHP or 100)
					target.currentHP = math.min(target.maxHP, target.currentHP + healAmt)
					-- Notify client
					if HealEventRE then
						HealEventRE:FireClient(player, {
							healerUid  = npc.uid,
							targetUid  = target.uid,
							healAmount = healAmt,
							targetHP   = target.currentHP,
							targetMaxHP = target.maxHP,
						})
					end
				end
			end
			-- Also heal the player
			if (state.playerHP or 0) > 0 and state.playerHP < state.playerMaxHP then
				local healAmt = NPC.GetHealAmount(npc, state.playerMaxHP or 100)
				state.playerHP = math.min(state.playerMaxHP, state.playerHP + healAmt)
				if HealEventRE then
					HealEventRE:FireClient(player, {
						healerUid   = npc.uid,
						targetPlayer = true,
						healAmount  = healAmt,
						playerHP    = state.playerHP,
						playerMaxHP = state.playerMaxHP,
					})
				end
			end
		end
	end
end

-- ============================================================
-- MONSTER DEATH
-- ============================================================
local function HandleMonsterDeath(player, monster, data, state)
	for i, e in ipairs(state.enemies) do
		if e.instanceId == monster.instanceId then
			table.remove(state.enemies, i)
			break
		end
	end

	local oldLevel = data.level
	local newLevel, newXP = XP.ProcessGain(data.level, data.currentXP, monster.xpReward)
	data.level     = newLevel
	data.currentXP = newXP
	GainXPRE:FireClient(player, {
		xpGained     = monster.xpReward,
		levelsGained = newLevel - oldLevel,
		newLevel     = newLevel,
	})

	local drops = Loot.RollMonsterLoot(monster)
	for _, drop in ipairs(drops) do
		if drop.itemType == "Currency" then
			data.gold = (data.gold or 0) + (drop.amount or 0)
			UpdateGoldRE:FireClient(player, data.gold)
		else
			local inv = Inventory.Deserialize(data.inventory)
			Inventory.AddItem(inv, drop)
			data.inventory = Inventory.Serialize(inv)
		end
	end
	LootDropRE:FireClient(player, drops)
	MonsterDiedRE:FireClient(player, { instanceId = monster.instanceId })
end

-- ============================================================
-- ENEMY RETALIATE
-- ============================================================
local function EnemyRetaliate(player, state, partyData, playerStats, attackingEnemy)
	if attackingEnemy.currentHP <= 0 then return false end

	local frontNPC = nil
	for _, m in ipairs(partyData.members) do
		if (m.currentHP or 0) > 0 then
			if not frontNPC or NPC.GetAttack(m) > NPC.GetAttack(frontNPC) then
				frontNPC = m
			end
		end
	end

	if frontNPC then
		local npcDef = NPC.GetDefense(frontNPC)
		local npcDmg = Combat.MonsterDamageToNPC(attackingEnemy, npcDef)
		frontNPC.currentHP = math.max(0, (frontNPC.currentHP or 0) - npcDmg)

		CombatResultRE:FireClient(player, {
			monsterAttack = true,
			monsterId     = attackingEnemy.instanceId,
			monsterName   = attackingEnemy.name,
			damage        = npcDmg,
			npcUid        = frontNPC.uid,
			npcHP         = frontNPC.currentHP,
			npcMaxHP      = frontNPC.maxHP,
		})

		if frontNPC.currentHP <= 0 then
			for _, m in ipairs(partyData.members) do
				if m.uid == frontNPC.uid then m.currentHP = 0 break end
			end
			PartySync:FireClient(player, partyData)
			local anyNPCAlive = false
			for _, m in ipairs(partyData.members) do
				if (m.currentHP or 0) > 0 then anyNPCAlive = true break end
			end
			if not anyNPCAlive and (state.playerHP or 0) <= 0 then
				DungeonService.HandlePlayerDeath(player)
				return true
			end
		end
	end

	if (state.playerHP or 0) > 0 then
		local playerDmg = Combat.MonsterDamageToPlayer(attackingEnemy, {
			defense       = playerStats.defense,
			attributes    = playerStats.attributes,
			weapon        = playerStats.weapon,
			equippedArmor = playerStats.equippedArmor,
		})
		state.playerHP = math.max(0, (state.playerHP or 0) - playerDmg)

		CombatResultRE:FireClient(player, {
			monsterAttack = true,
			monsterId     = attackingEnemy.instanceId,
			damage        = playerDmg,
			playerHP      = state.playerHP,
			playerMaxHP   = state.playerMaxHP,
		})

		if state.playerHP <= 0 then
			local anyNPCAlive = false
			for _, m in ipairs(partyData.members) do
				if (m.currentHP or 0) > 0 then anyNPCAlive = true break end
			end
			if anyNPCAlive then
				PlayerDeathRE:FireClient(player, { playerOnly = true })
			else
				PlayerDeathRE:FireClient(player, {})
				DungeonService.HandlePlayerDeath(player)
				return true
			end
		end
	end

	return false
end

-- ============================================================
-- COMBAT ROUND
-- Turn order: Assassins first -> Player -> other NPCs (sorted by ATK)
-- After each attacker, one enemy retaliates
-- Healers process at end of round
-- ============================================================
local function RunCombatRound(player, state)
	local data = DataService.GetData(player)
	if not data or state.isPaused then return false end

	local partyData   = Party.Deserialize(data.party)
	local playerStats = GetPlayerStats(data)

	state.enemyTurnIndex = state.enemyTurnIndex or 1

	local function GetRetaliatingEnemy()
		local living = {}
		for _, e in ipairs(state.enemies) do
			if e.currentHP > 0 then table.insert(living, e) end
		end
		if #living == 0 then return nil end
		state.enemyTurnIndex = ((state.enemyTurnIndex - 1) % #living) + 1
		local enemy = living[state.enemyTurnIndex]
		state.enemyTurnIndex = state.enemyTurnIndex + 1
		return enemy
	end

	local function AttackWeakestEnemy()
		local target, lowestHP = nil, math.huge
		for _, e in ipairs(state.enemies) do
			if e.currentHP > 0 and e.currentHP < lowestHP then
				lowestHP = e.currentHP
				target = e
			end
		end
		return target
	end

	-- Build sorted NPC list: Assassins first, then by ATK desc, Healers last
	local aliveMembers = {}
	for _, m in ipairs(partyData.members) do
		if (m.currentHP or 0) > 0 then table.insert(aliveMembers, m) end
	end
	table.sort(aliveMembers, function(a, b)
		local aIsAssassin = NPC.IsAssassin(a) and 1 or 0
		local bIsAssassin = NPC.IsAssassin(b) and 1 or 0
		local aIsHealer   = NPC.IsHealer(a) and 1 or 0
		local bIsHealer   = NPC.IsHealer(b) and 1 or 0
		-- Assassins go first, healers last
		if aIsAssassin ~= bIsAssassin then return aIsAssassin > bIsAssassin end
		if aIsHealer ~= bIsHealer then return aIsHealer < bIsHealer end
		return NPC.GetAttack(a) > NPC.GetAttack(b)
	end)

	-- ---- ASSASSINS ATTACK FIRST ----
	for _, npc in ipairs(aliveMembers) do
		if not NPC.IsAssassin(npc) then break end
		if #state.enemies == 0 then break end
		if state.isPaused then break end

		local target = AttackWeakestEnemy()
		if target then
			local npcWeapon = npc.equipped and npc.equipped.MainHand
			local dmg = Combat.CalculateDamage(
				{ attack = npc.attack or 1, weapon = npcWeapon, attributes = { Attack = 0 } },
				{ defense = target.defense or 0, isFlying = target.isFlying or false, isBoss = target.isBoss or false }
			)
			target.currentHP = math.max(0, target.currentHP - dmg)
			CombatResultRE:FireClient(player, {
				npcAttack   = true,
				npcName     = npc.name .. " (Assassin)",
				npcUid      = npc.uid,
				npcHP       = npc.currentHP,
				npcMaxHP    = npc.maxHP,
				targetId    = target.instanceId,
				damage      = dmg,
				targetHP    = target.currentHP,
				targetMaxHP = target.maxHP,
			})
			if target.currentHP <= 0 then
				HandleMonsterDeath(player, target, data, state)
				if #state.enemies == 0 then
					data.party = Party.Serialize(partyData)
					DungeonService.CompleteFloor(player)
					return true
				end
			end
		end

		if #state.enemies > 0 then
			local retaliator = GetRetaliatingEnemy()
			if retaliator then
				local ended = EnemyRetaliate(player, state, partyData, playerStats, retaliator)
				if ended then return true end
			end
		end
	end

	-- ---- PLAYER'S TURN ----
	if (state.playerHP or 0) > 0 and #state.enemies > 0 then
		local target = AttackWeakestEnemy()
		if target then
			local dmg = Combat.CalculateDamage(
				{ attack = playerStats.attack, weapon = playerStats.weapon, attributes = playerStats.attributes },
				{ defense = target.defense or 0, isFlying = target.isFlying or false, isBoss = target.isBoss or false }
			)
			target.currentHP = math.max(0, target.currentHP - dmg)
			CombatResultRE:FireClient(player, {
				playerAttack = true,
				targetId     = target.instanceId,
				damage       = dmg,
				targetHP     = target.currentHP,
				targetMaxHP  = target.maxHP,
				playerHP     = state.playerHP,
				playerMaxHP  = state.playerMaxHP,
			})
			if target.currentHP <= 0 then
				HandleMonsterDeath(player, target, data, state)
				if #state.enemies == 0 then
					data.party = Party.Serialize(partyData)
					DungeonService.CompleteFloor(player)
					return true
				end
			end
		end
	end

	if #state.enemies > 0 then
		local retaliator = GetRetaliatingEnemy()
		if retaliator then
			local ended = EnemyRetaliate(player, state, partyData, playerStats, retaliator)
			if ended then return true end
		end
	end

	-- ---- REMAINING NPCs (non-assassin) ----
	for _, npc in ipairs(aliveMembers) do
		if NPC.IsAssassin(npc) then continue end -- already went
		if NPC.IsHealer(npc) then continue end    -- healers don't attack
		if #state.enemies == 0 then break end
		if state.isPaused then break end

		local target = AttackWeakestEnemy()
		if target then
			local npcWeapon = npc.equipped and npc.equipped.MainHand
			local dmg = Combat.CalculateDamage(
				{ attack = npc.attack or 1, weapon = npcWeapon, attributes = { Attack = 0 } },
				{ defense = target.defense or 0, isFlying = target.isFlying or false, isBoss = target.isBoss or false }
			)
			target.currentHP = math.max(0, target.currentHP - dmg)
			CombatResultRE:FireClient(player, {
				npcAttack   = true,
				npcName     = npc.name,
				npcUid      = npc.uid,
				npcHP       = npc.currentHP,
				npcMaxHP    = npc.maxHP,
				targetId    = target.instanceId,
				damage      = dmg,
				targetHP    = target.currentHP,
				targetMaxHP = target.maxHP,
			})
			if target.currentHP <= 0 then
				HandleMonsterDeath(player, target, data, state)
				if #state.enemies == 0 then
					data.party = Party.Serialize(partyData)
					DungeonService.CompleteFloor(player)
					return true
				end
			end
		end

		if #state.enemies > 0 then
			local retaliator = GetRetaliatingEnemy()
			if retaliator then
				local ended = EnemyRetaliate(player, state, partyData, playerStats, retaliator)
				if ended then return true end
			end
		end
	end

	-- ---- HEALERS HEAL AT END OF ROUND ----
	ProcessHealers(player, state, partyData)

	data.party = Party.Serialize(partyData)
	-- Sync updated HP to client after healing
	PartySync:FireClient(player, partyData)
	return false
end

-- ============================================================
-- START FLOOR
-- ============================================================
function DungeonService.StartFloor(player)
	local data = DataService.GetData(player)
	if not data then return end

	local floor     = data.floor or 1
	local enemies   = Dungeon.BuildFloorEnemies(floor)
	local partyData = Party.Deserialize(data.party)

	for _, m in ipairs(partyData.members) do
		m.currentHP = m.maxHP
	end
	data.party = Party.Serialize(partyData)

	local stats = GetPlayerStats(data)

	floorStates[player.UserId] = {
		floor       = floor,
		enemies     = enemies,
		isPaused    = false,
		playerHP    = stats.hp,
		playerMaxHP = stats.hp,
		startTime   = tick(),
	}

	FloorStartRE:FireClient(player, {
		floor   = floor,
		enemies = enemies,
		party   = partyData,
	})

	print("[DungeonService] " .. player.Name .. " started Floor " .. floor)
end

function DungeonService.GetFloorState(player)
	return floorStates[player.UserId]
end

-- ============================================================
-- COMPLETE FLOOR
-- ============================================================
function DungeonService.CompleteFloor(player)
	local data = DataService.GetData(player)
	if not data then return end

	local floor     = data.floor or 1
	local xpBonus   = Dungeon.FloorClearXP(floor)
	local goldBonus = Dungeon.FloorClearGold(floor)
	data.gold = (data.gold or 0) + goldBonus

	local lootDrops = Loot.RollFloorClearLoot(floor)
	local gearDrops = {}
	for _, drop in ipairs(lootDrops) do
		if drop.itemType ~= "Currency" then
			table.insert(gearDrops, drop)
			local inv = Inventory.Deserialize(data.inventory)
			Inventory.AddItem(inv, drop)
			data.inventory = Inventory.Serialize(inv)
		end
	end

	local oldLevel        = data.level
	local newLevel, newXP = XP.ProcessGain(data.level, data.currentXP, xpBonus)
	local levelsGained    = newLevel - oldLevel
	data.level            = newLevel
	data.currentXP        = newXP
	data.floor            = Dungeon.NextFloor(floor)

	UpdateLeaderboard(player, floor)

	do
		local totalEarned = Attributes.PointsForLevel(data.level)
		local spentPoints = 0
		if data.attributes then
			for _, v in pairs(data.attributes) do spentPoints = spentPoints + v end
		end
		local AttributeSyncRE = Remotes:FindFirstChild("AttributeSync")
		if AttributeSyncRE then
			AttributeSyncRE:FireClient(player, {
				level           = data.level,
				attributes      = data.attributes,
				availablePoints = math.max(0, totalEarned - spentPoints),
			})
		end
	end

	FloorCompleteRE:FireClient(player, {
		completedFloor = floor,
		nextFloor      = data.floor,
		xpGained       = xpBonus,
		goldGained     = goldBonus,
		levelsGained   = levelsGained,
		loot           = gearDrops,
	})
	GainXPRE:FireClient(player, {
		xpGained     = xpBonus,
		levelsGained = levelsGained,
		newLevel     = data.level,
	})
	LootDropRE:FireClient(player, gearDrops)
	UpdateGoldRE:FireClient(player, data.gold)

	DataService.SavePlayer(player)
	floorStates[player.UserId] = nil
	print("[DungeonService] " .. player.Name .. " completed Floor " .. floor)
end

-- ============================================================
-- PLAYER DEATH
-- ============================================================
function DungeonService.HandlePlayerDeath(player)
	local data = DataService.GetData(player)
	if data then
		local state = floorStates[player.UserId]
		if not data.floorHistory then data.floorHistory = {} end
		local killedBy = "Unknown"
		if state and state.enemies and #state.enemies > 0 then
			killedBy = state.enemies[1].name or "Enemy"
			if state.enemies[1].isBoss then killedBy = "BOSS: "..killedBy end
		end
		table.insert(data.floorHistory, 1, {
			floor     = data.floor or 1,
			killedBy  = killedBy,
			timestamp = os.time(),
		})
		if #data.floorHistory > 20 then
			table.remove(data.floorHistory, #data.floorHistory)
		end
		data.floor = 1
		DataService.SavePlayer(player)
		FloorHistoryRE:FireClient(player, data.floorHistory)
	end
	floorStates[player.UserId] = nil
	PlayerDeathRE:FireClient(player, { message = "You died! Returning to Floor 1." })
end

-- ============================================================
-- PAUSE / RESUME
-- ============================================================
PauseRE.OnServerEvent:Connect(function(player)
	local s = floorStates[player.UserId]
	if s then s.isPaused = true end
end)

ResumeRE.OnServerEvent:Connect(function(player)
	local s = floorStates[player.UserId]
	if s then s.isPaused = false end
end)

-- ============================================================
-- MAIN TURN LOOP (2 seconds per round)
-- ============================================================
task.spawn(function()
	while true do
		task.wait(2)
		for _, player in ipairs(Players:GetPlayers()) do
			local state = floorStates[player.UserId]
			if state and not state.isPaused and #state.enemies > 0 then
				RunCombatRound(player, state)
			end
		end
	end
end)

-- ============================================================
-- REQUEST START FLOOR
-- ============================================================
local RequestStartFloorRE = Remotes:WaitForChild("RequestStartFloor")
RequestStartFloorRE.OnServerEvent:Connect(function(player)
	local data = DataService.GetData(player)
	if not data then return end
	data.floor = data.floor or 1
	DungeonService.StartFloor(player)
end)

-- ============================================================
-- GET LEADERBOARD
-- ============================================================
local GetLeaderboardRF = Remotes:WaitForChild("GetLeaderboard")
GetLeaderboardRF.OnServerInvoke = function(_player, count)
	return DungeonService.GetTopFloors(count or 100)
end

Players.PlayerAdded:Connect(function(player) task.wait(3) end)
Players.PlayerRemoving:Connect(function(player)
	floorStates[player.UserId] = nil
end)

return DungeonService
