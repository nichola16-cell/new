-- NPC.lua
-- BUG FIX: Rarities table now ordered RAREST?COMMON so GetRarityFromRoll
-- correctly matches low internal rolls to rare tiers instead of falling
-- through to the Common fallback every single time.

local Items = require(script.Parent.Items)
local NPC = {}

NPC.Classes = {
	Swordsman = { className="Swordsman", baseHP=80,  baseAttack=15, baseDefense=8,  preferredSlot="MainHand",  preferredType="Sword", attackSpeed=1.8, description="High damage dealer.",           role="damage"   },
	Archer    = { className="Archer",    baseHP=60,  baseAttack=13, baseDefense=5,  preferredSlot="MainHand",  preferredType="Bow",   attackSpeed=1.3, description="Bonus vs flying. Fragile.",    role="damage"   },
	Mage      = { className="Mage",      baseHP=55,  baseAttack=18, baseDefense=4,  preferredSlot="MainHand",  preferredType="Staff", attackSpeed=2.0, description="AOE attacks. Very fragile.",   role="damage"   },
	Tank      = { className="Tank",      baseHP=150, baseAttack=8,  baseDefense=20, preferredSlot="Chestplate",preferredType=nil,     attackSpeed=3.0, description="Absorbs damage. Low offense.", role="tank"     },
	Healer    = { className="Healer",    baseHP=65,  baseAttack=6,  baseDefense=6,  preferredSlot="MainHand",  preferredType="Staff", attackSpeed=2.5, description="Heals party each turn.",       role="healer"   },
	Assassin  = { className="Assassin",  baseHP=50,  baseAttack=20, baseDefense=4,  preferredSlot="MainHand",  preferredType="Sword", attackSpeed=1.0, description="Always strikes first.",        role="assassin" },
}

NPC.RollCost = 50
NPC.ROLL_MAX  = 100000000  -- 100 million; fits in Luau math.random

-- ============================================================
-- RARITY TABLE — ORDERED RAREST FIRST
-- Internal roll: math.random(1, 100000000)
--   Low numbers  (1–110000)        = rare   bands
--   High numbers (40000001–100M)   = common bands
-- The loop checks rarest first so roll=5 correctly hits
-- Transcendent (1–10000) before anything else.
-- Display number shown to player: HIGHER = RARER (gacha-style)
-- ============================================================
-- Stats are balanced against floor enemies:
-- Floor 1 enemies: ~20-40 HP, ~5-8 ATK, ~2-5 DEF (from Monsters.lua)
-- Common NPCs should feel helpful but not trivial at floor 1
-- Transcendent NPCs should feel godly at high floors (~floor 100+)
-- Scale: each tier is roughly 3-5x the previous
NPC.Rarities = {
	{ name="Transcendent", rollMin=1,        rollMax=10000,     displayMin=1000000,  displayMax=100000000, statMin=2000,  statMax=8000,  healPct=0.40, dropChance="0.01%" },
	{ name="Divine",       rollMin=10001,     rollMax=60000,     displayMin=100000,   displayMax=999999,    statMin=800,   statMax=3000,  healPct=0.40, dropChance="0.05%" },
	{ name="Mythic",       rollMin=60001,     rollMax=110000,    displayMin=10000,    displayMax=99999,     statMin=350,   statMax=1200,  healPct=0.40, dropChance="0.05%" },
	{ name="Legendary",    rollMin=110001,    rollMax=1000000,   displayMin=1000,     displayMax=9999,      statMin=150,   statMax=500,   healPct=0.35, dropChance="0.89%" },
	{ name="Epic",         rollMin=1000001,   rollMax=5000000,   displayMin=600,      displayMax=999,       statMin=60,    statMax=180,   healPct=0.28, dropChance="4%"    },
	{ name="Rare",         rollMin=5000001,   rollMax=15000000,  displayMin=100,      displayMax=200,       statMin=25,    statMax=70,    healPct=0.20, dropChance="10%"   },
	{ name="Uncommon",     rollMin=15000001,  rollMax=40000000,  displayMin=10,       displayMax=50,        statMin=10,    statMax=28,    healPct=0.15, dropChance="25%"   },
	{ name="Common",       rollMin=40000001,  rollMax=100000000, displayMin=1,        displayMax=9,         statMin=3,     statMax=12,    healPct=0.10, dropChance="60%"   },
}

-- Fast name?entry lookup for UI
NPC.RarityByName = {}
for _, r in ipairs(NPC.Rarities) do NPC.RarityByName[r.name] = r end

-- Returns correct rarity entry. Ordered rarest?common so first match wins.
function NPC.GetRarityFromRoll(roll)
	for _, rarity in ipairs(NPC.Rarities) do
		if roll >= rarity.rollMin and roll <= rarity.rollMax then
			return rarity
		end
	end
	warn("[NPC] roll=" .. tostring(roll) .. " matched no band — defaulting Common")
	return NPC.RarityByName["Common"]
end

-- Map internal roll ? display number (higher = rarer)
function NPC.GetDisplayNumber(roll)
	local r    = NPC.GetRarityFromRoll(roll)
	local band = r.rollMax - r.rollMin
	local disp = r.displayMax - r.displayMin
	if band <= 0 then return r.displayMax end
	return math.floor(r.displayMin + (roll - r.rollMin) / band * disp)
end

-- "1000000" ? "1,000,000"
function NPC.FormatRollNumber(n)
	local s = tostring(math.floor(n or 0))
	return s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

-- Compact stat display: 50000 ? "50.0K", 5000000 ? "5.00M"
function NPC.CompactStat(n)
	n = math.floor(n or 0)
	if     n >= 1000000 then return string.format("%.2fM", n/1000000)
	elseif n >= 1000    then return string.format("%.1fK", n/1000)
	else return tostring(n) end
end

function NPC.Roll()
	local classes     = {"Swordsman","Archer","Mage","Tank","Healer","Assassin"}
	local chosenClass = classes[math.random(1, #classes)]
	local classData   = NPC.Classes[chosenClass]

	local roll       = math.random(1, NPC.ROLL_MAX)
	local rarityData = NPC.GetRarityFromRoll(roll)
	local displayNum = NPC.GetDisplayNumber(roll)

	local function rStat() return math.random(rarityData.statMin, rarityData.statMax) end

	local npc = {
		uid           = tostring(os.time()) .. tostring(math.random(10000,99999)),
		className     = chosenClass,
		name          = chosenClass,
		maxHP         = rStat(),
		attack        = rStat(),
		defense       = rStat(),
		attackSpeed   = classData.attackSpeed,
		preferredType = classData.preferredType,
		role          = classData.role,
		inventory     = {},
		equipped      = { MainHand=nil, Chestplate=nil },
		internalRoll  = roll,
		rollNumber    = displayNum,
		rarityName    = rarityData.name,
		dropChance    = rarityData.dropChance,
		healPercent   = classData.role == "healer" and rarityData.healPct or 0,
	}
	npc.currentHP = npc.maxHP
	return npc
end

function NPC.AutoEquip(npcData, item)
	if not item then return end
	local cur = npcData.equipped[item.slot]
	if not cur or (item.attackBonus or 0)>(cur.attackBonus or 0) or (item.defenseBonus or 0)>(cur.defenseBonus or 0) then
		npcData.equipped[item.slot] = item
	end
end

function NPC.GetAttack(n)  return (n.attack  or 1) + (n.equipped and n.equipped.MainHand   and (n.equipped.MainHand.attackBonus   or 0) or 0) end
function NPC.GetDefense(n) return (n.defense or 0) + (n.equipped and n.equipped.Chestplate and (n.equipped.Chestplate.defenseBonus or 0) or 0) end
function NPC.IsHealer(n)   return n.role == "healer"   or n.className == "Healer"   end
function NPC.IsAssassin(n) return n.role == "assassin" or n.className == "Assassin" end
function NPC.GetHealAmount(h, maxHP) return math.floor(maxHP * (h.healPercent or 0.10)) end

return NPC
