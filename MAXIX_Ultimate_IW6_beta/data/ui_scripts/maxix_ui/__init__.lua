-- MAXIX ULTIMATE IW6 (beta) - Complete 12-Sector Floating Non-Host LUI Menu, Name Studio & Persistence Engine
-- Automatically loaded by AlterWare IW6 (data/ui_scripts/maxix_ui/__init__.lua)
-- Works BOTH Pre-Game (Main Menu / Lobby / Barracks / Alien) AND In-Game (on ANY Server, Host or Non-Host!)
-- Crash-Proof Architecture:
--   * Single module table M + NH (only 2 top-level locals, well below HavokScript's 60-upvalue limit)
--   * Delayed safe F5 bind after boot (zero ExecNow/SetDvarString/openMenu during UIRoot init)
--   * ZERO runtime registerAnimationState() calls (all states pre-registered statically once at build)
--   * ZERO non-zero animation durations (0ms instant switches only)
--   * Strict type-matched IW6 dvar getters (NEVER call GetDvarString on float/int/bool/enum!)
--   * Instant in-memory M.prefs + `seta` + STATSGROUP_COMMON persistence (Themes, Language, Ranks, Classes work live!)
--   * 100% pure ASCII + dirty-caching + menu_close cleanup + re-entrancy guard

if game and game.issingleplayer and game:issingleplayer() then
	return
end

if _G.__maxix_ui_loaded then
	return
end
_G.__maxix_ui_loaded = true

local M = {}

-- =========================================================================
-- 1) PALETTES, THEMES & SHARED PERSISTENCE TABLES
-- =========================================================================
M.RAINBOW_COLORS = { "^1", "^2", "^3", "^5", "^6", "^4", "^1", "^2", "^3", "^5" }
M.GOLD_RED_COLORS = { "^3", "^1", "^3", "^1", "^3", "^1", "^3", "^1", "^3", "^1" }
M.CYBER_COLORS = { "^5", "^6", "^5", "^6", "^5", "^6", "^5", "^6", "^5", "^6" }
M.MODE_PREFIX = {
	red = "^1",
	green = "^2",
	yellow = "^3",
	cyan = "^5",
	purple = "^6",
}

M.MP_THEMES = {
	[0] = "orange", [1] = "crimson", [2] = "cyan", [3] = "green",
	[4] = "purple", [5] = "gold", [6] = "ice", [7] = "rainbow",
}
M.ALIEN_THEMES = {
	[0] = "biogreen", [1] = "cryptid", [2] = "venom", [3] = "crimson",
	[4] = "plasma", [5] = "orange", [6] = "ghost", [7] = "rainbow",
}
M.CLASS_MODES = {
	[0] = "", [1] = "rainbow", [2] = "gold_red", [3] = "cyber",
	[4] = "red", [5] = "green", [6] = "yellow", [7] = "cyan",
	[8] = "purple", [9] = "default",
}

M.MP_THEME_IDS = { orange = 0, crimson = 1, cyan = 2, green = 3, purple = 4, gold = 5, ice = 6, rainbow = 7 }
M.ALIEN_THEME_IDS = { biogreen = 0, cryptid = 1, venom = 2, crimson = 3, plasma = 4, orange = 5, ghost = 6, rainbow = 7 }
M.CLASS_MODE_IDS = { [""] = 0, rainbow = 1, gold_red = 2, cyber = 3, red = 4, green = 5, yellow = 6, cyan = 7, purple = 8, default = 9 }

M.STATIC_THEME_KEYS = { "orange", "crimson", "cyan", "green", "purple", "gold", "ice" }
M.RAINBOW_THEME_SEQ = { "crimson", "orange", "gold", "green", "cyan", "purple" }

M.THEME_RGB = {
	orange  = { r = 1.00, g = 0.55, b = 0.08 },
	crimson = { r = 0.96, g = 0.14, b = 0.22 },
	cyan    = { r = 0.06, g = 0.84, b = 1.00 },
	green   = { r = 0.14, g = 0.96, b = 0.36 },
	purple  = { r = 0.68, g = 0.24, b = 1.00 },
	gold    = { r = 1.00, g = 0.80, b = 0.12 },
	ice     = { r = 0.84, g = 0.95, b = 1.00 },
}

M.STUDIO_CHARS = {
	"A","B","C","D","E","F","G","H","I","J","K","L","M",
	"N","O","P","Q","R","S","T","U","V","W","X","Y","Z",
	"a","b","c","d","e","f","g","h","i","j","k","l","m",
	"n","o","p","q","r","s","t","u","v","w","x","y","z",
	"0","1","2","3","4","5","6","7","8","9","_","-","[","]"," "
}

-- Immediate in-memory source of truth (synced with seta + STATSGROUP_COMMON!)
M.prefs = {
	loaded = false,
	lang = "en",
	mpTheme = "orange",
	alienTheme = "biogreen",
	classMode = "",
	customRank = 0,
	customPrestige = nil,
}

M.last_applied_class_seq = -1
M.last_applied_class_mode = ""

-- Private hook tracker (NEVER write custom fields onto locked IW6 LUI module tables!)
M.hooked = {
	rank = {},
	cacLoadout = {},
	cacCustom = {},
	roots = {},
	uiRootNew = false,
	flowReqAdd = false,
}

-- =========================================================================
-- 2) SAFE ENGINE HELPERS (STRICT TYPE-MATCHED DVAR GETTERS FOR IW6 UNION!)
--    NEVER call Engine.GetDvarString() on float/int/bool/enum dvars!
-- =========================================================================
function M.isInFrontendSafe()
	if not Engine or type(Engine.InFrontend) ~= "function" then
		return false
	end
	local ok, val = pcall(Engine.InFrontend)
	return (ok and val == true)
end

-- ONLY for DVAR_TYPE_STRING dvars: name, mapname, g_gametype, maxix_*
function M.safeGetDvarString(name)
	if not Engine or type(Engine.GetDvarString) ~= "function" or type(name) ~= "string" then
		return ""
	end
	local ok, val = pcall(Engine.GetDvarString, name)
	if ok and type(val) == "string" then
		return val
	end
	return ""
end

-- ONLY for maxix_* string dvars storing integer digits
function M.safeGetDvarInt(name, defaultVal)
	local strVal = M.safeGetDvarString(name)
	if strVal ~= "" then
		local n = tonumber(strVal)
		if n then
			return math.floor(n)
		end
	end
	return defaultVal or 0
end

-- ONLY for native DVAR_TYPE_BOOL dvars (sv_running, cl_rawInput, aimassist_enabled)
function M.safeGetDvarBool(name, defaultVal)
	if Engine and type(Engine.GetDvarBool) == "function" then
		local ok, val = pcall(Engine.GetDvarBool, name)
		if ok and type(val) == "boolean" then
			return val
		end
	end
	return (defaultVal == true)
end

-- ONLY for native DVAR_TYPE_INT / DVAR_TYPE_ENUMERATION dvars (com_maxfps, cg_drawFPS, cg_drawPing, cg_chatHeight, cg_chatTime)
function M.safeGetNativeInt(name, defaultVal)
	if Engine and type(Engine.GetDvarInt) == "function" then
		local ok, val = pcall(Engine.GetDvarInt, name)
		if ok and type(val) == "number" then
			return math.floor(val)
		end
	end
	return defaultVal
end

-- ONLY for native DVAR_TYPE_FLOAT dvars (cg_fov, cg_fovScale, cg_gun_x, sensitivity, snd_volume)
function M.safeGetNativeFloat(name, defaultVal)
	if Engine and type(Engine.GetDvarFloat) == "function" then
		local ok, val = pcall(Engine.GetDvarFloat, name)
		if ok and type(val) == "number" then
			return val
		end
	end
	return defaultVal
end

function M.safeExec(cmd)
	if not Engine or type(cmd) ~= "string" then
		return
	end
	if type(Engine.ExecNow) == "function" then
		pcall(Engine.ExecNow, cmd)
	elseif type(Engine.Exec) == "function" then
		pcall(Engine.Exec, cmd)
	end
end

-- Creates AND archives string dvars via `seta` (unlike Engine.SetDvarString which fails on new dvars!)
function M.safeSetDvarString(name, val)
	if not Engine or type(name) ~= "string" or type(val) ~= "string" then
		return
	end
	local clean = string.gsub(val, '["\r\n;]', "")
	M.safeExec('seta ' .. name .. ' "' .. clean .. '"')
	if type(Engine.SetDvarString) == "function" then
		pcall(Engine.SetDvarString, name, clean)
	end
end

function M.getSafeFont()
	if CoD and CoD.TextSettings then
		if CoD.TextSettings.NormalFont and CoD.TextSettings.NormalFont.Font then
			return CoD.TextSettings.NormalFont.Font
		end
		if CoD.TextSettings.BodyFont and CoD.TextSettings.BodyFont.Font then
			return CoD.TextSettings.BodyFont.Font
		end
	end
	if type(RegisterFont) == "function" then
		local ok, f = pcall(RegisterFont, "fonts/normalFont")
		if ok and f then return f end
	end
	return nil
end

function M.getSafeBoldFont()
	if CoD and CoD.TextSettings and CoD.TextSettings.BoldFont and CoD.TextSettings.BoldFont.Font then
		return CoD.TextSettings.BoldFont.Font
	end
	return M.getSafeFont()
end

-- =========================================================================
-- 3) PERMANENT PERSISTENCE (IN-MEMORY M.prefs + seta + STATSGROUP_COMMON)
-- =========================================================================
function M.readCommonChunk(controller, fieldName)
	if not Engine then return 0 end
	local ctrl = controller or 0
	local commonGroup = (CoD and CoD.StatsGroup) and CoD.StatsGroup.Common or nil
	if type(Engine.GetPlayerData) == "function" and commonGroup ~= nil then
		local ok, val = pcall(Engine.GetPlayerData, ctrl, commonGroup, fieldName, 0)
		if ok and type(val) == "number" and val > 0 then
			return math.floor(val)
		end
	end
	if type(Engine.GetPlayerDataEx) == "function" and commonGroup ~= nil then
		local ok, val = pcall(Engine.GetPlayerDataEx, ctrl, commonGroup, fieldName, 0)
		if ok and type(val) == "number" and val > 0 then
			return math.floor(val)
		end
	end
	return 0
end

function M.decodeCommonPrefs(controller)
	local low = M.readCommonChunk(controller, "connectionIDChunkLow")
	local high = M.readCommonChunk(controller, "connectionIDChunkHigh")
	local prefs = {}

	if low >= 770000000 and low < 780000000 then
		local rem = low - 770000000
		local langId = math.floor(rem / 1000000)
		rem = rem - (langId * 1000000)
		local mpThemeId = math.floor(rem / 10000)
		rem = rem - (mpThemeId * 10000)
		local alienThemeId = math.floor(rem / 100)
		local classModeId = rem - (alienThemeId * 100)

		prefs.lang = (langId == 1) and "fr" or "en"
		prefs.mpTheme = M.MP_THEMES[mpThemeId] or "orange"
		prefs.alienTheme = M.ALIEN_THEMES[alienThemeId] or "biogreen"
		prefs.classMode = M.CLASS_MODES[classModeId] or ""
	end

	if high >= 780000000 and high < 790000000 then
		local rem = high - 780000000
		local prestCode = math.floor(rem / 100000)
		local customRank = rem - (prestCode * 100000)
		if customRank > 0 then prefs.customRank = customRank end
		if prestCode > 0 then prefs.customPrestige = prestCode - 1 end
	end

	return prefs
end

function M.restorePersistentPrefs(controller)
	local prefs = M.decodeCommonPrefs(controller or 0)

	local dvLang = M.safeGetDvarString("maxix_lang")
	if dvLang == "fr" or dvLang == "en" then
		M.prefs.lang = dvLang
	elseif prefs.lang then
		M.prefs.lang = prefs.lang
	end

	local dvRb = M.safeGetDvarInt("maxix_menu_rainbow", -1)
	local dvTheme = M.safeGetDvarString("maxix_menu_theme")
	if dvRb == 1 then
		M.prefs.mpTheme = "rainbow"
	elseif M.THEME_RGB[dvTheme] then
		M.prefs.mpTheme = dvTheme
	elseif prefs.mpTheme then
		M.prefs.mpTheme = prefs.mpTheme
	end

	local dvAlRb = M.safeGetDvarInt("maxix_alien_rainbow", -1)
	local dvAlTheme = M.safeGetDvarString("maxix_alien_theme")
	if dvAlRb == 1 then
		M.prefs.alienTheme = "rainbow"
	elseif dvAlTheme ~= "" then
		M.prefs.alienTheme = dvAlTheme
	elseif prefs.alienTheme then
		M.prefs.alienTheme = prefs.alienTheme
	end

	local dvCls = M.safeGetDvarString("maxix_class_mode")
	if dvCls ~= "" then
		M.prefs.classMode = dvCls
	elseif prefs.classMode and prefs.classMode ~= "" then
		M.prefs.classMode = prefs.classMode
	end

	local dvRank = M.safeGetDvarInt("maxix_custom_rank", 0)
	if dvRank > 60 then
		M.prefs.customRank = dvRank
	elseif prefs.customRank and prefs.customRank > 60 then
		M.prefs.customRank = prefs.customRank
	end

	local dvPrest = M.safeGetDvarString("maxix_custom_prestige")
	if dvPrest ~= "" and tonumber(dvPrest) then
		M.prefs.customPrestige = math.floor(tonumber(dvPrest))
	elseif prefs.customPrestige ~= nil then
		M.prefs.customPrestige = prefs.customPrestige
	end

	M.prefs.loaded = true
end

pcall(M.restorePersistentPrefs, 0)

function M.saveCommonPrefs(updates)
	if not M.prefs.loaded then
		pcall(M.restorePersistentPrefs, 0)
	end

	if updates.lang == "fr" or updates.lang == "en" then
		M.prefs.lang = updates.lang
	end
	if updates.mpTheme ~= nil then
		M.prefs.mpTheme = updates.mpTheme
	end
	if updates.alienTheme ~= nil then
		M.prefs.alienTheme = updates.alienTheme
	end
	if updates.classMode ~= nil then
		M.prefs.classMode = updates.classMode
	end
	if updates.customRank ~= nil then
		local cr = math.floor(tonumber(updates.customRank) or 0)
		if cr > 99999 then cr = 99999 end
		if cr < 0 then cr = 0 end
		M.prefs.customRank = cr
	end
	if updates.customPrestige ~= nil then
		local cp = math.floor(tonumber(updates.customPrestige) or 0)
		if cp > 10 then cp = 10 end
		if cp < 0 then cp = 0 end
		M.prefs.customPrestige = cp
	end

	local lang = M.prefs.lang or "en"
	local mpTheme = M.prefs.mpTheme or "orange"
	local alienTheme = M.prefs.alienTheme or "biogreen"
	local classMode = M.prefs.classMode or ""
	local customRank = M.prefs.customRank or 0
	local customPrestige = M.prefs.customPrestige

	local langId = (lang == "fr") and 1 or 0
	local mpTid = M.MP_THEME_IDS[mpTheme] or 0
	local alTid = M.ALIEN_THEME_IDS[alienTheme] or 0
	local clsId = M.CLASS_MODE_IDS[classMode] or 0

	local packedLow = 770000000 + (langId * 1000000) + (mpTid * 10000) + (alTid * 100) + clsId
	local prestCode = 0
	if customPrestige ~= nil and customPrestige >= 0 then
		prestCode = customPrestige + 1
	end
	local packedHigh = 780000000 + (prestCode * 100000) + customRank

	-- Write via `seta` (creates + saves in config_mp.cfg so GSC & LUI both read it immediately!)
	M.safeSetDvarString("maxix_lang", lang)
	if mpTheme == "rainbow" then
		M.safeSetDvarString("maxix_menu_rainbow", "1")
	else
		M.safeSetDvarString("maxix_menu_rainbow", "0")
		M.safeSetDvarString("maxix_menu_theme", mpTheme)
	end
	if alienTheme == "rainbow" then
		M.safeSetDvarString("maxix_alien_rainbow", "1")
	else
		M.safeSetDvarString("maxix_alien_rainbow", "0")
		M.safeSetDvarString("maxix_alien_theme", alienTheme)
	end
	M.safeSetDvarString("maxix_class_mode", classMode)
	M.safeSetDvarString("maxix_custom_rank", tostring(customRank))
	if customPrestige ~= nil then
		M.safeSetDvarString("maxix_custom_prestige", tostring(customPrestige))
	end

	-- Persist permanently to IW6 STATSGROUP_COMMON on disk!
	M.safeExec("setPlayerDataInt connectionIDChunkLow 0 " .. tostring(packedLow))
	M.safeExec("setPlayerDataInt connectionIDChunkHigh 0 " .. tostring(packedHigh))
end

function M.getActiveLang()
	if M.prefs.lang == "fr" or M.prefs.lang == "en" then
		return M.prefs.lang
	end
	local dv = M.safeGetDvarString("maxix_lang")
	if dv == "fr" or dv == "en" then
		M.prefs.lang = dv
		return dv
	end
	return "en"
end

function M.getCustomRank()
	if M.prefs.loaded then
		if M.prefs.customRank and M.prefs.customRank > 60 then
			return M.prefs.customRank
		end
		return 0
	end
	local dv = M.safeGetDvarInt("maxix_custom_rank", 0)
	if dv > 60 then return dv end
	return 0
end

function M.getActiveClassMode()
	if M.prefs.loaded then
		return M.prefs.classMode or ""
	end
	return M.safeGetDvarString("maxix_class_mode")
end

-- =========================================================================
-- 4) COLORED CLASS NAMES & CUSTOM RANK HOOKS (10 SLOTS + RANK 999)
-- =========================================================================
function M.buildColoredClassName(mode, slot)
	if not mode or mode == "" then return nil end
	local idx = tonumber(slot)
	if not idx or idx < 0 or idx > 9 then return nil end
	local num = idx + 1
	if mode == "rainbow" then
		return (M.RAINBOW_COLORS[num] or "^3") .. "MaXix Ult " .. tostring(num)
	elseif mode == "gold_red" then
		return (M.GOLD_RED_COLORS[num] or "^3") .. "MaXix Ult " .. tostring(num)
	elseif mode == "cyber" then
		return (M.CYBER_COLORS[num] or "^5") .. "MaXix Ult " .. tostring(num)
	elseif mode == "default" then
		if idx < 6 then return "Loadout " .. tostring(num) else return "Equip. sup. " .. tostring(idx - 5) end
	elseif M.MODE_PREFIX[mode] then
		return M.MODE_PREFIX[mode] .. "MaXix Ult " .. tostring(num)
	end
	return nil
end

function M.trySetLoadoutNameClient(controller, statsGroup, squadLoc, sq, slot, name)
	if not M.isInFrontendSafe() or not Engine then return end
	local ctrl = controller or 0
	if type(Engine.SetPlayerData) == "function" and statsGroup ~= nil then
		pcall(Engine.SetPlayerData, ctrl, statsGroup, squadLoc, sq, "loadouts", slot, "name", name)
	end
end

function M.syncClassNamesIfNeeded(controller, forceApply)
	if not M.isInFrontendSafe() then return end
	if not M.prefs.loaded then pcall(M.restorePersistentPrefs, controller or 0) end

	local mode = M.getActiveClassMode()
	local seq = M.safeGetDvarInt("maxix_class_seq", 0)
	if mode == "" then return end
	if not forceApply and seq == M.last_applied_class_seq and mode == M.last_applied_class_mode then return end

	M.last_applied_class_seq = seq
	M.last_applied_class_mode = mode

	local rankedGroup = (CoD and CoD.StatsGroup) and CoD.StatsGroup.Ranked or nil
	local privateGroup = (CoD and CoD.StatsGroup) and (CoD.StatsGroup.Private or CoD.StatsGroup.Ranked) or nil

	for slot = 0, 5 do
		local newName = M.buildColoredClassName(mode, slot)
		if newName then
			for sq = 0, 9 do
				M.trySetLoadoutNameClient(controller, rankedGroup, "squadMembers", sq, slot, newName)
			end
			for psq = 0, 5 do
				M.trySetLoadoutNameClient(controller, privateGroup, "privateMatchSquadMembers", psq, slot, newName)
			end
		end
	end

	if Cac and type(Cac.SetCustomClassName) == "function" then
		local activeSq = 0
		if type(Cac.GetActiveSquadMember) == "function" then
			local okSq, sqVal = pcall(Cac.GetActiveSquadMember, controller or 0)
			if okSq and type(sqVal) == "number" then activeSq = sqVal end
		end
		for slot = 0, 9 do
			local newName = M.buildColoredClassName(mode, slot)
			if newName then
				pcall(Cac.SetCustomClassName, controller or 0, "privateMatchSquadMembers", activeSq, "loadouts", slot, newName)
				pcall(Cac.SetCustomClassName, controller or 0, "squadMembers", activeSq, "loadouts", slot, newName)
			end
		end
	end

	M.safeExec("uploadStats")
end

if Engine and type(Engine.TableLookup) == "function" then
	local orig_TableLookup = Engine.TableLookup
	Engine.TableLookup = function(file, searchCol, searchVal, returnCol)
		local res = orig_TableLookup(file, searchCol, searchVal, returnCol)
		if res == "60" and type(file) == "string" and string.lower(file) == "mp/ranktable.csv" then
			if tonumber(searchCol) == 0 and tostring(searchVal) == "59" then
				local customRank = M.getCustomRank()
				if customRank > 60 then return tostring(customRank) end
			end
		end
		return res
	end
end

function M.hookRankTable(rankMod)
	if not rankMod or type(rankMod) ~= "table" then return end
	if type(rankMod.GetRankDisplay) == "function" and not M.hooked.rank[rankMod] then
		M.hooked.rank[rankMod] = true
		local orig_GetRankDisplay = rankMod.GetRankDisplay
		rankMod.GetRankDisplay = function(rank, ...)
			local res = orig_GetRankDisplay(rank, ...)
			local customRank = M.getCustomRank()
			if customRank > 60 and (tonumber(rank) == 59 or tostring(res) == "60") then
				return tostring(customRank)
			end
			return res
		end
	end
end
M.hookRankTable(Rank)
if package and package.loaded then
	M.hookRankTable(package.loaded["LUI.mp_menus.Rank"])
	M.hookRankTable(package.loaded["LUI.Rank"])
end

function M.resolveColoredOverride(mode, classLoc, slot)
	if not mode or mode == "" or mode == "default" then return nil end
	if classLoc ~= nil then
		if type(classLoc) ~= "string" then return nil end
		local lowerLoc = string.lower(classLoc)
		if string.find(lowerLoc, "default") then return nil end
		local effectiveSlot = tonumber(slot)
		if not effectiveSlot then return nil end
		if string.find(lowerLoc, "extra") and effectiveSlot >= 0 and effectiveSlot <= 3 then
			effectiveSlot = effectiveSlot + 6
		end
		return M.buildColoredClassName(mode, effectiveSlot)
	end
	return M.buildColoredClassName(mode, slot)
end

function M.hookCacTable(cacMod)
	if not cacMod or type(cacMod) ~= "table" then return end
	if type(cacMod.GetLoadoutName) == "function" and not M.hooked.cacLoadout[cacMod] then
		M.hooked.cacLoadout[cacMod] = true
		local orig_GetLoadoutName = cacMod.GetLoadoutName
		cacMod.GetLoadoutName = function(controller, squadLoc, squadMemberIndex, classLoc, slot, ...)
			if M.isInFrontendSafe() then M.syncClassNamesIfNeeded(controller, false) end
			local overrideName = M.resolveColoredOverride(M.getActiveClassMode(), classLoc, slot)
			if overrideName then return overrideName end
			return orig_GetLoadoutName(controller, squadLoc, squadMemberIndex, classLoc, slot, ...)
		end
	end
	if type(cacMod.GetCustomClassName) == "function" and not M.hooked.cacCustom[cacMod] then
		M.hooked.cacCustom[cacMod] = true
		local orig_GetCustomClassName = cacMod.GetCustomClassName
		cacMod.GetCustomClassName = function(controller, squadLoc, squadMemberIndex, classLoc, slot, ...)
			if M.isInFrontendSafe() then M.syncClassNamesIfNeeded(controller, false) end
			local overrideName = M.resolveColoredOverride(M.getActiveClassMode(), classLoc, slot)
			if overrideName then return overrideName end
			return orig_GetCustomClassName(controller, squadLoc, squadMemberIndex, classLoc, slot, ...)
		end
	end
end
M.hookCacTable(Cac)
if package and package.loaded then
	M.hookCacTable(package.loaded["LUI.mp_menus.Cac"])
	M.hookCacTable(package.loaded["LUI.Cac"])
end

if M.isInFrontendSafe() then
	pcall(M.syncClassNamesIfNeeded, 0, false)
end

-- =========================================================================
-- 5) COLORED PLAYER NAME ENGINE (STRIP, COLORIZE, RAINBOW, LETTER BUILDER)
-- =========================================================================
function M.stripColorCodes(s)
	if type(s) ~= "string" then return "" end
	return string.gsub(s, "%^[0-9]", "")
end

function M.sanitizePlayerName(s)
	if type(s) ~= "string" then return "" end
	local clean = string.gsub(s, '["\r\n;]', "")
	if string.len(clean) > 28 then
		clean = string.sub(clean, 1, 28)
	end
	return clean
end

function M.applyPlayerName(newName)
	local clean = M.sanitizePlayerName(newName)
	if clean == "" then return false end
	M.safeExec('name "' .. clean .. '"')
	M.safeSetDvarString("name", clean)
	return true
end

function M.buildPatternName(rawBase, palette)
	local base = M.stripColorCodes(rawBase)
	if base == "" then base = "MaXix" end
	local out = ""
	local ci = 1
	for i = 1, string.len(base) do
		local ch = string.sub(base, i, i)
		if ch == " " then
			out = out .. " "
		else
			local prefix = palette[((ci - 1) % #palette) + 1]
			if string.len(out) + 3 <= 28 then
				out = out .. prefix .. ch
				ci = ci + 1
			elseif string.len(out) + 1 <= 28 then
				out = out .. ch
			end
		end
	end
	return out
end

-- =========================================================================
-- 6) COMPLETE 12-SECTOR FLOATING NON-HOST LUI MENU (100% STATIC-STATE!)
-- =========================================================================
local NH = {
	open = false,
	busy = false,
	boundF5 = false,
	bootTicks = 0,
	catIdx = 1,
	optIdx = 1,
	subPage = nil,        -- nil or "name_studio"
	draftName = "",
	studioCharIdx = 1,
	studioColIdx = 0,
	statusMsg = "",
	rainbowStep = 1,
	lastToggleReq = "",
	held = {},
	root = nil,
	overlay = nil,
	hintBadge = nil,
	elems = {},
	-- Local live state cache for all client settings (zero unverified GetDvar* calls!)
	vals = {
		-- Account
		prestige = 10,
		announcer = 0,
		-- Visuals
		fov = 65,
		fovScale = 1.0,
		gunX = 0.0,
		gunY = 0.0,
		gunZ = 0.0,
		drawGun = 1,
		dof = 1,
		distortion = 1,
		-- Graphics & Film
		brightness = 0.0,
		filmEnable = 0,
		filmContrast = 1.4,
		filmDesat = 0.2,
		filmInvert = 0,
		blood = 1,
		brass = 1,
		aaMode = "2xMSAA",
		-- HUD & Crosshair
		drawCrosshair = 1,
		crossDynamic = 0,
		crossEnemy = 1,
		crossAlpha = 1.0,
		crossNames = 1,
		friendlyAlways = 0,
		drawViewpos = 0,
		draw2D = 1,
		damageFlash = 0,
		damageDir = 1,
		hints = 1,
		-- Perf & Net
		maxfps = 0,
		drawFPS = "Off",
		drawPing = 0,
		maxpackets = 125,
		packetdup = 2,
		rate = 25000,
		drawSnap = 0,
		drawScript = 0,
		-- Controls
		rawInput = 1,
		aimAssist = 1,
		sens = 5.0,
		mFilter = 0,
		stickDz = 0.20,
		btnDz = 0.13,
		fastScroll = 0,
		freelook = 1,
		-- Audio & Chat
		vol = 100,
		volFloat = 1.0,
		snd3D = 1,
		sndEq = 1,
		sndReverb = 1,
		footsteps = 1,
		chatH = 4,
		chatT = 12000,
	},
}

function NH.isFr()
	return (M.getActiveLang() == "fr")
end

function NH.tr(en, fr)
	if NH.isFr() then return fr else return en end
end

function NH.isRainbowActive()
	if M.prefs.loaded then
		return (M.prefs.mpTheme == "rainbow")
	end
	return (M.safeGetDvarInt("maxix_menu_rainbow", 0) == 1)
end

function NH.getActiveThemeKey()
	if NH.isRainbowActive() then
		return M.RAINBOW_THEME_SEQ[((NH.rainbowStep - 1) % #M.RAINBOW_THEME_SEQ) + 1]
	end
	if M.THEME_RGB[M.prefs.mpTheme] then
		return M.prefs.mpTheme
	end
	return "orange"
end

function NH.setStatus(en, fr)
	NH.statusMsg = NH.tr(en, fr)
end

function NH.cycleList(list, cur)
	for i = 1, #list do
		if list[i] == cur then
			return list[(i % #list) + 1]
		end
	end
	return list[1]
end

function NH.readFloat(dvarName, cacheKey, fallback)
	local v = M.safeGetNativeFloat(dvarName, nil)
	if type(v) == "number" then
		NH.vals[cacheKey] = v
		return v
	end
	if NH.vals[cacheKey] ~= nil then
		return NH.vals[cacheKey]
	end
	return fallback
end

function NH.readInt(dvarName, cacheKey, fallback)
	local v = M.safeGetNativeInt(dvarName, nil)
	if type(v) == "number" then
		NH.vals[cacheKey] = v
		return v
	end
	if NH.vals[cacheKey] ~= nil then
		return NH.vals[cacheKey]
	end
	return fallback
end

function NH.readBool(dvarName, cacheKey, fallback)
	local b = M.safeGetDvarBool(dvarName, NH.vals[cacheKey] ~= nil and (NH.vals[cacheKey] == 1) or (fallback == 1))
	local v = b and 1 or 0
	NH.vals[cacheKey] = v
	return v
end

function NH.readDrawFps()
	local idx = M.safeGetNativeInt("cg_drawFPS", nil)
	local names = { [0] = "Off", [1] = "Simple", [2] = "Verbose" }
	if type(idx) == "number" and names[idx] then
		NH.vals.drawFPS = names[idx]
		return names[idx]
	end
	return NH.vals.drawFPS or "Off"
end

function NH.onOff(v)
	return (v and v ~= 0) and "^2ON^7" or "^1OFF^7"
end

function NH.getCategories()
	return {
		{ id = "name",     en = "NAME & COLOR",  fr = "NOM & COULEUR" },
		{ id = "classes",  en = "10 CLASSES",    fr = "10 CLASSES" },
		{ id = "account",  en = "ACCOUNT/RANK",  fr = "COMPTE & RANG" },
		{ id = "visuals",  en = "VISUALS & FOV", fr = "VISUELS & FOV" },
		{ id = "graphics", en = "GRAPHICS/FILM", fr = "GRAPHISMES" },
		{ id = "hud",      en = "HUD & CROSSHR", fr = "HUD & VISEUR" },
		{ id = "perf",     en = "PERF & NET",    fr = "PERF & RESEAU" },
		{ id = "controls", en = "CONTROLS/PAD",  fr = "CONTROLES" },
		{ id = "audio",    en = "AUDIO & CHAT",  fr = "AUDIO & CHAT" },
		{ id = "nav",      en = "LOBBY & SERV",  fr = "LOBBY & SERV" },
		{ id = "info",     en = "LIVE INFO",     fr = "INFOS LIVE" },
		{ id = "themes",   en = "THEMES & LANG", fr = "THEMES & LANG" },
	}
end

function NH.getOptions()
	local inFront = M.isInFrontendSafe()
	local curName = M.safeGetDvarString("name")
	if curName == "" then curName = "Player" end

	-- SUBPAGE: Built-in Letter Studio (works with Controller & Keyboard!)
	if NH.subPage == "name_studio" then
		local ch = M.STUDIO_CHARS[NH.studioCharIdx] or "A"
		local chDisp = (ch == " ") and "[SPACE]" or ch
		return {
			{
				label = NH.tr("Draft: ", "Apercu: ") .. (NH.draftName ~= "" and NH.draftName or "(empty)"),
				action = function()
					if NH.draftName ~= "" then
						M.applyPlayerName(NH.draftName)
						NH.setStatus("^2Name applied: ^7" .. NH.draftName, "^2Nom applique : ^7" .. NH.draftName)
					end
				end
			},
			{
				label = NH.tr("Pick Char (L/R): < ", "Lettre (G/D) : < ") .. chDisp .. " >",
				onLeft = function()
					NH.studioCharIdx = NH.studioCharIdx - 1
					if NH.studioCharIdx < 1 then NH.studioCharIdx = #M.STUDIO_CHARS end
				end,
				onRight = function()
					NH.studioCharIdx = NH.studioCharIdx + 1
					if NH.studioCharIdx > #M.STUDIO_CHARS then NH.studioCharIdx = 1 end
				end,
				action = function()
					if string.len(NH.draftName) < 26 then NH.draftName = NH.draftName .. ch end
				end
			},
			{
				label = NH.tr("+ Add Selected Char", "+ Ajouter Lettre"),
				action = function()
					if string.len(NH.draftName) < 26 then NH.draftName = NH.draftName .. ch end
				end
			},
			{
				label = NH.tr("+ Color Code (^1^2^3^5^6)", "+ Code Couleur (^1^2^3^5^6)"),
				action = function()
					local cols = { "^1", "^2", "^3", "^5", "^6", "^7", "^4", "^0" }
					NH.studioColIdx = ((NH.studioColIdx or 0) % #cols) + 1
					if string.len(NH.draftName) <= 24 then
						NH.draftName = NH.draftName .. cols[NH.studioColIdx]
					end
					NH.setStatus("Added color " .. cols[NH.studioColIdx], "Code couleur ajoute : " .. cols[NH.studioColIdx])
				end
			},
			{
				label = NH.tr("Backspace (Delete Last)", "Effacer Dernier Car."),
				action = function()
					local n = string.len(NH.draftName)
					if n > 0 then NH.draftName = string.sub(NH.draftName, 1, n - 1) end
				end
			},
			{
				label = NH.tr("Clear Draft", "Vider le Texte"),
				action = function() NH.draftName = "" end
			},
			{
				label = NH.tr("Apply Rainbow To Draft", "Mettre en Arc-en-Ciel"),
				action = function()
					NH.draftName = M.buildPatternName(NH.draftName, { "^1", "^2", "^3", "^5", "^6" })
				end
			},
			{
				label = NH.tr("^2APPLY & SAVE NAME", "^2VALIDER & SAUVER NOM"),
				action = function()
					if NH.draftName ~= "" then
						M.applyPlayerName(NH.draftName)
						if inFront then
							NH.setStatus("^2Name saved: ^7" .. NH.draftName, "^2Nom sauvegarde : ^7" .. NH.draftName)
						else
							NH.setStatus("^2Saved! Applies next map/lobby", "^2Sauve! Actif au prochain lobby/map")
						end
					end
				end
			},
			{
				label = NH.tr("< BACK", "< RETOUR"),
				action = function() NH.subPage = nil; NH.optIdx = 1 end
			},
		}
	end

	local cats = NH.getCategories()
	local cid = cats[NH.catIdx].id

	-- 1) NAME & COLOR STUDIO
	if cid == "name" then
		local function setColoredPrefix(code, cname)
			local base = M.stripColorCodes(curName)
			if base == "" then base = "MaXix" end
			local res = code .. base
			M.applyPlayerName(res)
			if inFront then
				NH.setStatus("^2Name -> ^7" .. res, "^2Nom -> ^7" .. res)
			else
				NH.setStatus("^2Saved (" .. cname .. ") -> next lobby/map", "^2Sauve (" .. cname .. ") -> prochain lobby/map")
			end
		end

		return {
			{
				label = NH.tr("Keyboard: Type Custom Name", "Clavier : Taper Nouveau Nom"),
				action = function()
					if Engine and type(Engine.OpenScreenKeyboard) == "function" then
						local kbType = (CoD and CoD.KeyboardInputTypes and CoD.KeyboardInputTypes.Normal) or 0
						local ok = pcall(Engine.OpenScreenKeyboard, 0, NH.tr("Enter Custom Name (^1-^7 colors OK)", "Entrez votre Nom (couleurs ^1-^7 OK)"), curName, 24, false, false, kbType)
						if ok then
							NH.setStatus("Type name & press Enter...", "Tapez le nom puis Entree...")
						else
							NH.draftName = M.stripColorCodes(curName)
							NH.subPage = "name_studio"
							NH.optIdx = 2
						end
					else
						NH.draftName = M.stripColorCodes(curName)
						NH.subPage = "name_studio"
						NH.optIdx = 2
					end
				end
			},
			{
				label = NH.tr("Letter Studio (Pad/Keys) >", "Editeur Lettres (Manette) >"),
				action = function()
					NH.draftName = curName
					NH.subPage = "name_studio"
					NH.optIdx = 2
				end
			},
			{
				label = NH.tr("^1R^2a^3i^5n^6b^1o^2w^7 Name (Auto)", "Nom ^1A^2r^3c^5-^6e^1n^2-^3C^5i^6e^1l^7 (Auto)"),
				action = function()
					local res = M.buildPatternName(curName, { "^1", "^2", "^3", "^5", "^6" })
					M.applyPlayerName(res)
					NH.setStatus("^2Name -> ^7" .. res, "^2Nom -> ^7" .. res)
				end
			},
			{
				label = NH.tr("^3Gold ^1& Red^7 Name", "Nom ^3Or ^1& Rouge^7"),
				action = function()
					local res = M.buildPatternName(curName, { "^3", "^1" })
					M.applyPlayerName(res)
					NH.setStatus("^2Name -> ^7" .. res, "^2Nom -> ^7" .. res)
				end
			},
			{
				label = NH.tr("^5Cyber ^6Cyan/Purple^7", "Nom ^5Cyber ^6Cyan/Violet^7"),
				action = function()
					local res = M.buildPatternName(curName, { "^5", "^6" })
					M.applyPlayerName(res)
					NH.setStatus("^2Name -> ^7" .. res, "^2Nom -> ^7" .. res)
				end
			},
			{
				label = NH.tr("^2Alien ^5Neon^7 Name", "Nom ^2Alien ^5Neon^7"),
				action = function()
					local res = M.buildPatternName(curName, { "^2", "^5" })
					M.applyPlayerName(res)
					NH.setStatus("^2Name -> ^7" .. res, "^2Nom -> ^7" .. res)
				end
			},
			{ label = NH.tr("^1Red^7 Name (^1)", "Nom ^1Rouge^7 (^1)"), action = function() setColoredPrefix("^1", "Red") end },
			{ label = NH.tr("^2Green^7 Name (^2)", "Nom ^2Vert^7 (^2)"), action = function() setColoredPrefix("^2", "Green") end },
			{ label = NH.tr("^3Yellow^7 Name (^3)", "Nom ^3Jaune^7 (^3)"), action = function() setColoredPrefix("^3", "Yellow") end },
			{ label = NH.tr("^5Cyan^7 Name (^5)", "Nom ^5Cyan^7 (^5)"), action = function() setColoredPrefix("^5", "Cyan") end },
			{
				label = NH.tr("Add ^3[MAXIX]^7 Tag", "Ajouter Tag ^3[MAXIX]^7"),
				action = function()
					local base = M.stripColorCodes(curName)
					base = string.gsub(base, "^%[MAXIX%]%s*", "")
					local res = "^3[^1MAXIX^3]^7 " .. base
					M.applyPlayerName(res)
					NH.setStatus("^2Name -> ^7" .. res, "^2Nom -> ^7" .. res)
				end
			},
			{
				label = NH.tr("Strip Colors (Clean)", "Retirer Couleurs"),
				action = function()
					local res = M.stripColorCodes(curName)
					if res == "" then res = "Player" end
					M.applyPlayerName(res)
					NH.setStatus("^2Clean name: ^7" .. res, "^2Nom nettoye : ^7" .. res)
				end
			},
		}
	end

	-- 2) 10 COLORED CLASSES
	if cid == "classes" then
		local function applyCls(mode, label)
			if not inFront then
				NH.setStatus("^3Lobby only! Go to Lobby to save classes", "^3Avant-partie uniquement (evite clcState=4)")
				return
			end
			M.saveCommonPrefs({ classMode = mode })
			M.syncClassNamesIfNeeded(0, true)
			NH.setStatus("^2All 10 classes -> " .. label, "^210 classes -> " .. label)
		end
		return {
			{ label = NH.tr("^1R^2a^3i^5n^6b^1o^2w^7 All 10 Classes", "10 Classes ^1A^2r^3c^5-^6e^1n^2-^3C^5i^6e^1l^7"), action = function() applyCls("rainbow", "Rainbow") end },
			{ label = NH.tr("^3Gold ^1& Red^7 Classes", "Classes ^3Or ^1& Rouge^7"), action = function() applyCls("gold_red", "Gold/Red") end },
			{ label = NH.tr("^5Cyber ^6Cyan/Purple^7", "Classes ^5Cyber ^6Cyan/Violet^7"), action = function() applyCls("cyber", "Cyber") end },
			{ label = NH.tr("^1Red^7 Classes", "Classes ^1Rouges^7"), action = function() applyCls("red", "Red") end },
			{ label = NH.tr("^2Green^7 Classes", "Classes ^2Vertes^7"), action = function() applyCls("green", "Green") end },
			{ label = NH.tr("^3Yellow^7 Classes", "Classes ^3Jaunes^7"), action = function() applyCls("yellow", "Yellow") end },
			{ label = NH.tr("^5Cyan^7 Classes", "Classes ^5Cyan^7"), action = function() applyCls("cyan", "Cyan") end },
			{ label = NH.tr("^6Purple^7 Classes", "Classes ^6Violettes^7"), action = function() applyCls("purple", "Purple") end },
			{ label = NH.tr("Restore Default Names", "Noms Par Defaut"), action = function() applyCls("default", "Default") end },
			{
				label = NH.tr("Force Sync & Upload Classes", "Forcer Sync & Sauvegarde"),
				action = function()
					if not inFront then
						NH.setStatus("^3Lobby only!", "^3Avant-partie uniquement !")
						return
					end
					M.syncClassNamesIfNeeded(0, true)
					NH.setStatus("^2Classes synced & uploaded!", "^2Classes synchronisees et sauvees !")
				end
			},
		}
	end

	-- 3) ACCOUNT & RANK (WORKS IMMEDIATELY WITH M.prefs + seta + STATSGROUP_COMMON + XP!)
	if cid == "account" then
		local curR = M.getCustomRank()
		local curP = M.prefs.customPrestige or NH.vals.prestige or 10
		local annNames = { [0] = "Default", [1] = "Snoop Dogg", [2] = "R. Lee Ermey", [3] = "Drill" }
		local curAnn = NH.vals.announcer or 0

		local function setR(val, prest)
			local effRank = (val > 60) and val or 0
			M.saveCommonPrefs({ customRank = effRank, customPrestige = prest })
			-- Ensure active squad member has Lv60 XP (1230080) so Rank 999 displays everywhere!
			if val > 60 then
				M.safeExec("setPlayerDataInt squadMembers 0 squadMemXP 1230080")
			end
			if prest ~= nil then
				NH.vals.prestige = prest
				M.safeExec("setReservedPlayerDataInt prestigeLevel " .. tostring(prest))
			end
			M.safeExec("uploadStats")
			NH.setStatus("^2Rank set: ^3" .. tostring(val) .. "^7 (re-open lobby/barracks to refresh)", "^2Rang actif : ^3" .. tostring(val) .. "^7 (sauvegarde sur disque !)")
		end

		return {
			{ label = NH.tr("^3Rank 999 + Prestige 10 (1-Click)", "^3Rang 999 + Prestige 10 (1-Clic)"), action = function() setR(999, 10) end },
			{ label = NH.tr("Set Custom Rank : 100", "Mettre Rang Perso : 100"), action = function() setR(100, nil) end },
			{ label = NH.tr("Set Custom Rank : 500", "Mettre Rang Perso : 500"), action = function() setR(500, nil) end },
			{ label = NH.tr("Set Custom Rank : 999", "Mettre Rang Perso : 999"), action = function() setR(999, nil) end },
			{ label = NH.tr("Set Custom Rank : 1337", "Mettre Rang Perso : 1337"), action = function() setR(1337, nil) end },
			{ label = NH.tr("Set Custom Rank : 9999", "Mettre Rang Perso : 9999"), action = function() setR(9999, nil) end },
			{ label = NH.tr("Reset Rank To 60 (Normal)", "Remettre Rang 60 (Normal)"), action = function() setR(60, nil) end },
			{
				label = NH.tr("Prestige (L/R) : ", "Prestige (G/D) : ") .. tostring(curP),
				onLeft = function()
					local v = math.max(0, curP - 1)
					setR((curR > 60) and curR or 60, v)
				end,
				onRight = function()
					local v = math.min(10, curP + 1)
					setR((curR > 60) and curR or 60, v)
				end,
				action = function()
					local v = (curP + 1) % 11
					setR((curR > 60) and curR or 60, v)
				end
			},
			{
				label = NH.tr("^2Unlock All (MP + Alien + Camos)", "^2Tout Debloquer (MP + Alien + Defis)"),
				action = function()
					M.safeExec("unlockstats")
					M.safeExec("setPlayerDataInt unlockPoints 5000")
					M.safeExec("uploadStats")
					NH.setStatus("^2Full Unlock All + 5000 Points + 5000 Teeth!", "^2Unlock All complet + 5000 Pts + 5000 Dents !")
				end
			},
			{
				label = NH.tr("Extinction Max (P25 + 5000 Teeth)", "Alien Max (P25 + 5000 Dents)"),
				action = function()
					M.safeExec("setPlayerDataInt alienPlayerStats prestige 25")
					M.safeExec("setPlayerDataInt alienPlayerStats rank 31")
					M.safeExec("setPlayerDataInt alienPlayerStats experience 1845000")
					M.safeExec("setReservedPlayerDataInt extinction_purchase_flags -1")
					M.safeExec("setReservedPlayerDataInt extinction_tokens 5000")
					M.safeExec("uploadStats")
					NH.setStatus("^2Extinction Prestige 25 + 5000 Teeth saved!", "^2Extinction Prestige 25 + 5000 Dents sauve !")
				end
			},
			{
				label = NH.tr("Announcer Voice (L/R): ", "Voix Commentateur : ") .. (annNames[curAnn] or tostring(curAnn)),
				onLeft = function()
					local v = (curAnn - 1) % 4
					NH.vals.announcer = v
					M.safeExec("setReservedPlayerDataInt mp_announcer_type " .. tostring(v))
					NH.setStatus("Announcer -> " .. (annNames[v] or v), "Voix -> " .. (annNames[v] or v))
				end,
				onRight = function()
					local v = (curAnn + 1) % 4
					NH.vals.announcer = v
					M.safeExec("setReservedPlayerDataInt mp_announcer_type " .. tostring(v))
					NH.setStatus("Announcer -> " .. (annNames[v] or v), "Voix -> " .. (annNames[v] or v))
				end,
				action = function()
					local v = (curAnn + 1) % 4
					NH.vals.announcer = v
					M.safeExec("setReservedPlayerDataInt mp_announcer_type " .. tostring(v))
					NH.setStatus("Announcer -> " .. (annNames[v] or v), "Voix -> " .. (annNames[v] or v))
				end
			},
			{
				label = NH.tr("Active Rank: ^3", "Rang Actif : ^3") .. ((curR > 60) and tostring(curR) or "60") .. "^7  |  P" .. tostring(curP),
				action = function()
					M.safeExec("uploadStats")
					NH.setStatus("^2Stats saved to disk.", "^2Stats sauvegardees sur disque.")
				end
			},
		}
	end

	-- 4) VISUALS & FOV (WORKS IN LOBBY AND NON-HOST SERVERS!)
	if cid == "visuals" then
		local curFov = math.floor(NH.readFloat("cg_fov", "fov", 65) + 0.5)
		if curFov < 65 then curFov = 65 end
		local curScale = math.floor(NH.readFloat("cg_fovScale", "fovScale", 1.0) * 100 + 0.5) / 100
		local curGunX = math.floor(NH.readFloat("cg_gun_x", "gunX", 0.0) * 10 + 0.5) / 10
		local curGunY = math.floor((NH.vals.gunY or 0.0) * 10 + 0.5) / 10
		local curGunZ = math.floor((NH.vals.gunZ or 0.0) * 10 + 0.5) / 10
		return {
			{
				label = NH.tr("^3ProMod Client 1-Click", "^3Pack ProMod Client 1-Clic"),
				action = function()
					NH.vals.fov = 110; NH.vals.fovScale = 1.1; NH.vals.gunX = 1.5
					NH.vals.dof = 0; NH.vals.distortion = 0; NH.vals.maxfps = 240; NH.vals.rawInput = 1
					M.safeExec("cg_fov 110")
					M.safeExec("cg_fovScale 1.1")
					M.safeExec("cg_gun_x 1.5")
					M.safeExec("r_dof_enable 0")
					M.safeExec("r_distortion 0")
					M.safeExec("com_maxfps 240")
					M.safeExec("cl_rawInput 1")
					NH.setStatus("^2ProMod Client active!", "^2Pack ProMod Client actif !")
				end
			},
			{
				label = "FOV (L/R) : " .. tostring(curFov),
				onLeft = function() local v = math.max(65, curFov - 5); NH.vals.fov = v; M.safeExec("cg_fov " .. tostring(v)) end,
				onRight = function() local v = math.min(120, curFov + 5); NH.vals.fov = v; M.safeExec("cg_fov " .. tostring(v)) end,
				action = function() local v = NH.cycleList({ 65, 80, 90, 100, 110, 120 }, curFov); NH.vals.fov = v; M.safeExec("cg_fov " .. tostring(v)) end
			},
			{ label = "FOV 90 (Balanced)", action = function() NH.vals.fov = 90; M.safeExec("cg_fov 90"); NH.setStatus("FOV 90", "FOV 90") end },
			{ label = "FOV 110 (ProMod)", action = function() NH.vals.fov = 110; M.safeExec("cg_fov 110"); NH.setStatus("FOV 110", "FOV 110") end },
			{ label = "FOV 120 (Max)", action = function() NH.vals.fov = 120; M.safeExec("cg_fov 120"); NH.setStatus("FOV 120", "FOV 120") end },
			{
				label = "FOV Scale (L/R) : " .. tostring(curScale),
				onLeft = function() local v = math.max(0.75, math.floor((curScale - 0.05) * 100 + 0.5) / 100); NH.vals.fovScale = v; M.safeExec("cg_fovScale " .. tostring(v)) end,
				onRight = function() local v = math.min(1.50, math.floor((curScale + 0.05) * 100 + 0.5) / 100); NH.vals.fovScale = v; M.safeExec("cg_fovScale " .. tostring(v)) end,
				action = function() local v = NH.cycleList({ 0.85, 1.0, 1.12, 1.25, 1.4 }, curScale); NH.vals.fovScale = v; M.safeExec("cg_fovScale " .. tostring(v)) end
			},
			{
				label = NH.tr("Gun Offset X (L/R) : ", "Arme Position X : ") .. tostring(curGunX),
				onLeft = function() local v = math.max(-1.0, math.floor((curGunX - 0.5) * 10 + 0.5) / 10); NH.vals.gunX = v; M.safeExec("cg_gun_x " .. tostring(v)) end,
				onRight = function() local v = math.min(2.0, math.floor((curGunX + 0.5) * 10 + 0.5) / 10); NH.vals.gunX = v; M.safeExec("cg_gun_x " .. tostring(v)) end,
				action = function() local v = NH.cycleList({ -0.5, 0, 0.5, 1.0, 1.5, 2.0 }, curGunX); NH.vals.gunX = v; M.safeExec("cg_gun_x " .. tostring(v)) end
			},
			{
				label = NH.tr("Gun Offset Y (L/R) : ", "Arme Position Y : ") .. tostring(curGunY),
				onLeft = function() local v = math.max(-2.0, math.floor((curGunY - 0.5) * 10 + 0.5) / 10); NH.vals.gunY = v; M.safeExec("cg_gun_y " .. tostring(v)) end,
				onRight = function() local v = math.min(2.0, math.floor((curGunY + 0.5) * 10 + 0.5) / 10); NH.vals.gunY = v; M.safeExec("cg_gun_y " .. tostring(v)) end,
				action = function() local v = NH.cycleList({ -1.0, 0, 1.0, 2.0 }, curGunY); NH.vals.gunY = v; M.safeExec("cg_gun_y " .. tostring(v)) end
			},
			{
				label = NH.tr("Gun Offset Z (L/R) : ", "Arme Position Z : ") .. tostring(curGunZ),
				onLeft = function() local v = math.max(-2.0, math.floor((curGunZ - 0.5) * 10 + 0.5) / 10); NH.vals.gunZ = v; M.safeExec("cg_gun_z " .. tostring(v)) end,
				onRight = function() local v = math.min(2.0, math.floor((curGunZ + 0.5) * 10 + 0.5) / 10); NH.vals.gunZ = v; M.safeExec("cg_gun_z " .. tostring(v)) end,
				action = function() local v = NH.cycleList({ -1.0, 0, 1.0 }, curGunZ); NH.vals.gunZ = v; M.safeExec("cg_gun_z " .. tostring(v)) end
			},
			{
				label = NH.tr("Show Weapon : ", "Afficher Arme : ") .. NH.onOff(NH.vals.drawGun),
				action = function()
					local nv = (NH.vals.drawGun == 1) and 0 or 1
					NH.vals.drawGun = nv
					M.safeExec("cg_drawGun " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Depth of Field (Blur) : ", "Flou Profondeur (DOF) : ") .. NH.onOff(NH.vals.dof),
				action = function()
					local nv = (NH.vals.dof == 1) and 0 or 1
					NH.vals.dof = nv
					M.safeExec("r_dof_enable " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Reset All Visuals", "Restaurer Visuels"),
				action = function()
					NH.vals.fov = 65; NH.vals.fovScale = 1.0; NH.vals.gunX = 0; NH.vals.gunY = 0; NH.vals.gunZ = 0
					NH.vals.drawGun = 1; NH.vals.dof = 1; NH.vals.distortion = 1
					M.safeExec("cg_fov 65"); M.safeExec("cg_fovScale 1.0"); M.safeExec("cg_gun_x 0")
					M.safeExec("cg_gun_y 0"); M.safeExec("cg_gun_z 0"); M.safeExec("cg_drawGun 1")
					M.safeExec("r_dof_enable 1"); M.safeExec("r_distortion 1")
					NH.setStatus("^2All visuals reset.", "^2Tous les visuels reinitialises.")
				end
			},
		}
	end

	-- 5) GRAPHICS & FILM TWEAKS (NEW! WORKS PRE-GAME & IN-GAME!)
	if cid == "graphics" then
		local br = math.floor((NH.vals.brightness or 0) * 100 + 0.5) / 100
		local ct = math.floor((NH.vals.filmContrast or 1.4) * 10 + 0.5) / 10
		local ds = math.floor((NH.vals.filmDesat or 0.2) * 10 + 0.5) / 10
		return {
			{
				label = NH.tr("Brightness (L/R) : ", "Luminosite (G/D) : ") .. tostring(br),
				onLeft = function() local v = math.max(-0.3, math.floor((br - 0.05) * 100 + 0.5) / 100); NH.vals.brightness = v; M.safeExec("r_brightness " .. tostring(v)) end,
				onRight = function() local v = math.min(0.4, math.floor((br + 0.05) * 100 + 0.5) / 100); NH.vals.brightness = v; M.safeExec("r_brightness " .. tostring(v)) end,
				action = function() local v = NH.cycleList({ -0.1, 0, 0.1, 0.2, 0.3 }, br); NH.vals.brightness = v; M.safeExec("r_brightness " .. tostring(v)) end
			},
			{
				label = NH.tr("Film Tweaks : ", "Filtres Cinema : ") .. NH.onOff(NH.vals.filmEnable),
				action = function()
					local nv = (NH.vals.filmEnable == 1) and 0 or 1
					NH.vals.filmEnable = nv
					M.safeExec("r_filmTweakEnable " .. tostring(nv))
				end
			},
			{
				label = NH.tr("^3Film: ProMod Vivid", "^3Filtre : ProMod Net"),
				action = function()
					NH.vals.filmEnable = 1; NH.vals.filmContrast = 1.6; NH.vals.filmDesat = 0.0; NH.vals.filmInvert = 0
					M.safeExec("r_filmTweakEnable 1")
					M.safeExec("r_filmTweakContrast 1.6")
					M.safeExec("r_filmTweakDesaturation 0")
					M.safeExec("r_filmTweakBrightness 0.05")
					M.safeExec("r_filmTweakLightTint 1.05 1.05 1.05")
					M.safeExec("r_filmTweakDarkTint 0.9 0.95 1.0")
					M.safeExec("r_filmTweakInvert 0")
					NH.setStatus("^2ProMod Vivid film active!", "^2Filtre ProMod Net actif !")
				end
			},
			{
				label = NH.tr("^1Film: Sunset / Warm", "^1Filtre : Coucher Soleil"),
				action = function()
					NH.vals.filmEnable = 1; NH.vals.filmContrast = 1.5; NH.vals.filmDesat = 0.05; NH.vals.filmInvert = 0
					M.safeExec("r_filmTweakEnable 1")
					M.safeExec("r_filmTweakContrast 1.5")
					M.safeExec("r_filmTweakDesaturation 0.05")
					M.safeExec("r_filmTweakLightTint 1.35 1.05 0.75")
					M.safeExec("r_filmTweakDarkTint 0.9 0.65 0.55")
					M.safeExec("r_filmTweakInvert 0")
					NH.setStatus("^2Sunset film active!", "^2Filtre Coucher Soleil actif !")
				end
			},
			{
				label = NH.tr("^5Film: Cold Cyber Blue", "^5Filtre : Cyber Bleu Froid"),
				action = function()
					NH.vals.filmEnable = 1; NH.vals.filmContrast = 1.5; NH.vals.filmDesat = 0.1; NH.vals.filmInvert = 0
					M.safeExec("r_filmTweakEnable 1")
					M.safeExec("r_filmTweakContrast 1.5")
					M.safeExec("r_filmTweakDesaturation 0.1")
					M.safeExec("r_filmTweakLightTint 0.85 1.1 1.35")
					M.safeExec("r_filmTweakDarkTint 0.55 0.75 1.05")
					M.safeExec("r_filmTweakInvert 0")
					NH.setStatus("^2Cyber Blue film active!", "^2Filtre Cyber Bleu actif !")
				end
			},
			{
				label = NH.tr("Film: Noir (B&W)", "Filtre : Noir & Blanc"),
				action = function()
					NH.vals.filmEnable = 1; NH.vals.filmContrast = 1.8; NH.vals.filmDesat = 1.0; NH.vals.filmInvert = 0
					M.safeExec("r_filmTweakEnable 1")
					M.safeExec("r_filmTweakContrast 1.8")
					M.safeExec("r_filmTweakDesaturation 1.0")
					M.safeExec("r_filmTweakInvert 0")
					NH.setStatus("^2Noir B&W film active!", "^2Filtre Noir & Blanc actif !")
				end
			},
			{
				label = NH.tr("Invert Colors (Trippy) : ", "Inverser Couleurs : ") .. NH.onOff(NH.vals.filmInvert),
				action = function()
					local nv = (NH.vals.filmInvert == 1) and 0 or 1
					NH.vals.filmInvert = nv
					if nv == 1 then NH.vals.filmEnable = 1; M.safeExec("r_filmTweakEnable 1") end
					M.safeExec("r_filmTweakInvert " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Contrast (L/R) : ", "Contraste (G/D) : ") .. tostring(ct),
				onLeft = function() local v = math.max(0.5, math.floor((ct - 0.1) * 10 + 0.5) / 10); NH.vals.filmEnable = 1; NH.vals.filmContrast = v; M.safeExec("r_filmTweakEnable 1"); M.safeExec("r_filmTweakContrast " .. tostring(v)) end,
				onRight = function() local v = math.min(2.5, math.floor((ct + 0.1) * 10 + 0.5) / 10); NH.vals.filmEnable = 1; NH.vals.filmContrast = v; M.safeExec("r_filmTweakEnable 1"); M.safeExec("r_filmTweakContrast " .. tostring(v)) end,
				action = function() local v = NH.cycleList({ 1.0, 1.4, 1.7, 2.0 }, ct); NH.vals.filmEnable = 1; NH.vals.filmContrast = v; M.safeExec("r_filmTweakEnable 1"); M.safeExec("r_filmTweakContrast " .. tostring(v)) end
			},
			{
				label = NH.tr("Distortion FX : ", "Distorsion FX : ") .. NH.onOff(NH.vals.distortion),
				action = function()
					local nv = (NH.vals.distortion == 1) and 0 or 1
					NH.vals.distortion = nv
					M.safeExec("r_distortion " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Blood & Brass : ", "Sang & Douilles : ") .. NH.onOff(NH.vals.blood),
				action = function()
					local nv = (NH.vals.blood == 1) and 0 or 1
					NH.vals.blood = nv; NH.vals.brass = nv
					M.safeExec("cg_blood " .. tostring(nv))
					M.safeExec("cg_brass " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Anti-Aliasing : ", "Anti-Aliasing : ") .. tostring(NH.vals.aaMode),
				action = function()
					local v = NH.cycleList({ "None", "FXAA", "2xMSAA", "4xMSAA" }, NH.vals.aaMode)
					NH.vals.aaMode = v
					M.safeExec("r_aaMode " .. v)
				end
			},
			{
				label = NH.tr("Reset Graphics & Film", "Restaurer Graphismes"),
				action = function()
					NH.vals.brightness = 0; NH.vals.filmEnable = 0; NH.vals.filmContrast = 1.4
					NH.vals.filmDesat = 0.2; NH.vals.filmInvert = 0; NH.vals.distortion = 1
					NH.vals.blood = 1; NH.vals.brass = 1
					M.safeExec("r_brightness 0"); M.safeExec("r_filmTweakEnable 0")
					M.safeExec("r_filmTweakInvert 0"); M.safeExec("r_distortion 1")
					M.safeExec("cg_blood 1"); M.safeExec("cg_brass 1")
					NH.setStatus("^2Graphics reset.", "^2Graphismes reinitialises.")
				end
			},
		}
	end

	-- 6) HUD & CROSSHAIR (NEW!)
	if cid == "hud" then
		local ca = math.floor((NH.vals.crossAlpha or 1.0) * 10 + 0.5) / 10
		return {
			{
				label = NH.tr("Crosshair : ", "Viseur (Crosshair) : ") .. NH.onOff(NH.vals.drawCrosshair),
				action = function()
					local nv = (NH.vals.drawCrosshair == 1) and 0 or 1
					NH.vals.drawCrosshair = nv
					M.safeExec("cg_drawCrosshair " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Dynamic Crosshair : ", "Viseur Dynamique : ") .. NH.onOff(NH.vals.crossDynamic),
				action = function()
					local nv = (NH.vals.crossDynamic == 1) and 0 or 1
					NH.vals.crossDynamic = nv
					M.safeExec("cg_crosshairDynamic " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Enemy Red Crosshair : ", "Viseur Rouge Ennemi : ") .. NH.onOff(NH.vals.crossEnemy),
				action = function()
					local nv = (NH.vals.crossEnemy == 1) and 0 or 1
					NH.vals.crossEnemy = nv
					M.safeExec("cg_crosshairEnemyColor " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Crosshair Opacity (L/R) : ", "Opacite Viseur : ") .. tostring(ca),
				onLeft = function() local v = math.max(0.2, math.floor((ca - 0.2) * 10 + 0.5) / 10); NH.vals.crossAlpha = v; M.safeExec("cg_crosshairAlpha " .. tostring(v)) end,
				onRight = function() local v = math.min(1.0, math.floor((ca + 0.2) * 10 + 0.5) / 10); NH.vals.crossAlpha = v; M.safeExec("cg_crosshairAlpha " .. tostring(v)) end,
				action = function() local v = NH.cycleList({ 0.2, 0.5, 0.8, 1.0 }, ca); NH.vals.crossAlpha = v; M.safeExec("cg_crosshairAlpha " .. tostring(v)) end
			},
			{
				label = NH.tr("Crosshair Names : ", "Noms Sous Viseur : ") .. NH.onOff(NH.vals.crossNames),
				action = function()
					local nv = (NH.vals.crossNames == 1) and 0 or 1
					NH.vals.crossNames = nv
					M.safeExec("cg_drawCrosshairNames " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Friendly Names Always : ", "Noms Allies Toujours : ") .. NH.onOff(NH.vals.friendlyAlways),
				action = function()
					local nv = (NH.vals.friendlyAlways == 1) and 0 or 1
					NH.vals.friendlyAlways = nv
					M.safeExec("cg_drawFriendlyNamesAlways " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Show Coordinates (XYZ) : ", "Afficher Coordonnees : ") .. NH.onOff(NH.vals.drawViewpos),
				action = function()
					local nv = (NH.vals.drawViewpos == 1) and 0 or 1
					NH.vals.drawViewpos = nv
					M.safeExec("cg_drawViewpos " .. tostring(nv))
				end
			},
			{
				label = NH.tr("2D Game HUD (Cinema) : ", "HUD 2D Jeu (Cinema) : ") .. NH.onOff(NH.vals.draw2D),
				action = function()
					local nv = (NH.vals.draw2D == 1) and 0 or 1
					NH.vals.draw2D = nv
					M.safeExec("cg_draw2D " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Damage Flash : ", "Flash Degats : ") .. NH.onOff(NH.vals.damageFlash),
				action = function()
					local nv = (NH.vals.damageFlash == 1) and 0 or 1
					NH.vals.damageFlash = nv
					M.safeExec("cg_drawDamageFlash " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Damage Direction : ", "Indicateur Degats : ") .. NH.onOff(NH.vals.damageDir),
				action = function()
					local nv = (NH.vals.damageDir == 1) and 0 or 1
					NH.vals.damageDir = nv
					M.safeExec("cg_drawDamageDirection " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Breath / Mantle Hints : ", "Aides Ecran (Saut/Resp) : ") .. NH.onOff(NH.vals.hints),
				action = function()
					local nv = (NH.vals.hints == 1) and 0 or 1
					NH.vals.hints = nv
					M.safeExec("cg_drawBreathHint " .. tostring(nv))
					M.safeExec("cg_drawMantleHint " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Reset HUD Settings", "Restaurer HUD"),
				action = function()
					NH.vals.drawCrosshair = 1; NH.vals.crossDynamic = 0; NH.vals.crossEnemy = 1
					NH.vals.crossAlpha = 1.0; NH.vals.crossNames = 1; NH.vals.friendlyAlways = 0
					NH.vals.drawViewpos = 0; NH.vals.draw2D = 1; NH.vals.damageFlash = 0
					NH.vals.damageDir = 1; NH.vals.hints = 1
					M.safeExec("cg_drawCrosshair 1"); M.safeExec("cg_crosshairDynamic 0")
					M.safeExec("cg_crosshairEnemyColor 1"); M.safeExec("cg_crosshairAlpha 1")
					M.safeExec("cg_drawCrosshairNames 1"); M.safeExec("cg_drawFriendlyNamesAlways 0")
					M.safeExec("cg_drawViewpos 0"); M.safeExec("cg_draw2D 1")
					M.safeExec("cg_drawDamageFlash 0"); M.safeExec("cg_drawDamageDirection 1")
					M.safeExec("cg_drawBreathHint 1"); M.safeExec("cg_drawMantleHint 1")
					NH.setStatus("^2HUD settings reset.", "^2HUD reinitialise.")
				end
			},
		}
	end

	-- 7) PERF & NETWORK
	if cid == "perf" then
		local curFps = NH.readInt("com_maxfps", "maxfps", 0)
		local drawFps = NH.readDrawFps()
		local drawPing = NH.readInt("cg_drawPing", "drawPing", 0)
		return {
			{
				label = NH.tr("^3FPS Boost 1-Click", "^3Boost FPS 1-Clic"),
				action = function()
					NH.vals.maxfps = 240; NH.vals.dof = 0; NH.vals.distortion = 0
					NH.vals.blood = 0; NH.vals.brass = 0; NH.vals.aaMode = "None"
					M.safeExec("com_maxfps 240")
					M.safeExec("r_dof_enable 0")
					M.safeExec("r_distortion 0")
					M.safeExec("cg_blood 0")
					M.safeExec("cg_brass 0")
					M.safeExec("r_aaMode None")
					NH.setStatus("^2FPS Boost applied (240cap + No DOF/AA)!", "^2Boost FPS applique (240cap + Sans Flou/AA) !")
				end
			},
			{
				label = NH.tr("FPS Cap (L/R) : ", "Limite FPS : ") .. ((curFps == 0) and NH.tr("UNLIMITED", "ILLIMITE") or tostring(curFps)),
				onLeft = function()
					local list = { 60, 85, 120, 144, 240, 333, 500, 0 }
					local idx = 1
					for i = 1, #list do if list[i] == curFps then idx = i break end end
					idx = (idx - 2) % #list + 1
					NH.vals.maxfps = list[idx]
					M.safeExec("com_maxfps " .. tostring(list[idx]))
				end,
				onRight = function()
					local v = NH.cycleList({ 60, 85, 120, 144, 240, 333, 500, 0 }, curFps)
					NH.vals.maxfps = v
					M.safeExec("com_maxfps " .. tostring(v))
				end,
				action = function()
					local v = NH.cycleList({ 60, 85, 120, 144, 240, 333, 500, 0 }, curFps)
					NH.vals.maxfps = v
					M.safeExec("com_maxfps " .. tostring(v))
				end
			},
			{
				label = NH.tr("Show FPS : ", "Afficher FPS : ") .. tostring(drawFps),
				action = function()
					local nextMap = { Off = "Simple", Simple = "Verbose", Verbose = "Off" }
					local nv = nextMap[tostring(drawFps)] or "Simple"
					NH.vals.drawFPS = nv
					M.safeExec("cg_drawFPS " .. nv)
				end
			},
			{
				label = NH.tr("Show Ping : ", "Afficher Ping : ") .. NH.onOff(drawPing),
				action = function()
					local nv = (drawPing > 0) and 0 or 1
					NH.vals.drawPing = nv
					M.safeExec("cg_drawPing " .. tostring(nv))
				end
			},
			{
				label = NH.tr("^2Optimize Client Network", "^2Optimiser Reseau Client"),
				action = function()
					NH.vals.maxpackets = 125; NH.vals.packetdup = 1; NH.vals.rate = 25000
					M.safeExec("cl_maxpackets 125")
					M.safeExec("cl_packetdup 1")
					M.safeExec("rate 25000")
					NH.setStatus("^2Net optimized (125pkts / 25000 rate)!", "^2Reseau optimise (125pkts / rate 25000) !")
				end
			},
			{
				label = "Max Packets : " .. tostring(NH.vals.maxpackets),
				action = function()
					local v = NH.cycleList({ 60, 100, 125 }, NH.vals.maxpackets)
					NH.vals.maxpackets = v
					M.safeExec("cl_maxpackets " .. tostring(v))
				end
			},
			{
				label = "Packet Dup : " .. tostring(NH.vals.packetdup),
				action = function()
					local v = NH.cycleList({ 0, 1, 2, 3 }, NH.vals.packetdup)
					NH.vals.packetdup = v
					M.safeExec("cl_packetdup " .. tostring(v))
				end
			},
			{
				label = "Net Rate : " .. tostring(NH.vals.rate),
				action = function()
					local v = NH.cycleList({ 15000, 25000, 50000 }, NH.vals.rate)
					NH.vals.rate = v
					M.safeExec("rate " .. tostring(v))
				end
			},
			{
				label = NH.tr("Show Net Snapshot : ", "Debug Snapshot : ") .. NH.onOff(NH.vals.drawSnap),
				action = function()
					local nv = (NH.vals.drawSnap == 1) and 0 or 1
					NH.vals.drawSnap = nv
					M.safeExec("cg_drawSnapshot " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Show Script Usage : ", "Debug Scripts : ") .. NH.onOff(NH.vals.drawScript),
				action = function()
					local nv = (NH.vals.drawScript == 1) and 0 or 1
					NH.vals.drawScript = nv
					M.safeExec("cg_drawScriptUsage " .. tostring(nv))
				end
			},
		}
	end

	-- 8) CONTROLS & CONTROLLER (NEW!)
	if cid == "controls" then
		local rawIn = NH.readBool("cl_rawInput", "rawInput", 1)
		local aimA = NH.readBool("aimassist_enabled", "aimAssist", 1)
		local sens = math.floor(NH.readFloat("sensitivity", "sens", 5.0) * 10 + 0.5) / 10
		local sDz = math.floor((NH.vals.stickDz or 0.2) * 100 + 0.5) / 100
		local bDz = math.floor((NH.vals.btnDz or 0.13) * 100 + 0.5) / 100
		return {
			{
				label = NH.tr("Sensitivity (L/R) : ", "Sensibilite (G/D) : ") .. tostring(sens),
				onLeft = function() local v = math.max(0.5, math.floor((sens - 0.5) * 10 + 0.5) / 10); NH.vals.sens = v; M.safeExec("sensitivity " .. tostring(v)) end,
				onRight = function() local v = math.min(30.0, math.floor((sens + 0.5) * 10 + 0.5) / 10); NH.vals.sens = v; M.safeExec("sensitivity " .. tostring(v)) end,
				action = function() local v = NH.cycleList({ 2, 4, 5, 8, 12, 16 }, math.floor(sens)); NH.vals.sens = v; M.safeExec("sensitivity " .. tostring(v)) end
			},
			{
				label = NH.tr("Raw Mouse Input : ", "Souris Brute (Raw) : ") .. NH.onOff(rawIn),
				action = function()
					local nv = (rawIn > 0) and 0 or 1
					NH.vals.rawInput = nv
					M.safeExec("cl_rawInput " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Mouse Smoothing : ", "Lissage Souris : ") .. NH.onOff(NH.vals.mFilter),
				action = function()
					local nv = (NH.vals.mFilter == 1) and 0 or 1
					NH.vals.mFilter = nv
					M.safeExec("m_filter " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Controller Aim Assist : ", "Aide Visee Manette : ") .. NH.onOff(aimA),
				action = function()
					local nv = (aimA > 0) and 0 or 1
					NH.vals.aimAssist = nv
					M.safeExec("aimassist_enabled " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Stick Deadzone (L/R) : ", "Zone Morte Stick : ") .. tostring(sDz),
				onLeft = function() local v = math.max(0.05, math.floor((sDz - 0.05) * 100 + 0.5) / 100); NH.vals.stickDz = v; M.safeExec("gpad_stick_deadzone_min " .. tostring(v)) end,
				onRight = function() local v = math.min(0.40, math.floor((sDz + 0.05) * 100 + 0.5) / 100); NH.vals.stickDz = v; M.safeExec("gpad_stick_deadzone_min " .. tostring(v)) end,
				action = function() local v = NH.cycleList({ 0.05, 0.10, 0.15, 0.20, 0.30 }, sDz); NH.vals.stickDz = v; M.safeExec("gpad_stick_deadzone_min " .. tostring(v)) end
			},
			{
				label = NH.tr("Trigger Deadzone (L/R) : ", "Zone Morte Gachette : ") .. tostring(bDz),
				onLeft = function() local v = math.max(0.05, math.floor((bDz - 0.04) * 100 + 0.5) / 100); NH.vals.btnDz = v; M.safeExec("gpad_button_deadzone " .. tostring(v)) end,
				onRight = function() local v = math.min(0.35, math.floor((bDz + 0.04) * 100 + 0.5) / 100); NH.vals.btnDz = v; M.safeExec("gpad_button_deadzone " .. tostring(v)) end,
				action = function() local v = NH.cycleList({ 0.05, 0.13, 0.20, 0.30 }, bDz); NH.vals.btnDz = v; M.safeExec("gpad_button_deadzone " .. tostring(v)) end
			},
			{
				label = NH.tr("Fast Menu Scroll : ", "Defilement Rapide : ") .. NH.onOff(NH.vals.fastScroll),
				action = function()
					local nv = (NH.vals.fastScroll == 1) and 0 or 1
					NH.vals.fastScroll = nv
					M.safeExec("gpad_menu_scroll_delay_first " .. ((nv == 1) and "140" or "420"))
				end
			},
			{
				label = NH.tr("Freelook : ", "Vue Libre : ") .. NH.onOff(NH.vals.freelook),
				action = function()
					local nv = (NH.vals.freelook == 1) and 0 or 1
					NH.vals.freelook = nv
					M.safeExec("cl_freelook " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Reset Controls", "Restaurer Controles"),
				action = function()
					NH.vals.sens = 5; NH.vals.rawInput = 1; NH.vals.mFilter = 0; NH.vals.aimAssist = 1
					NH.vals.stickDz = 0.2; NH.vals.btnDz = 0.13; NH.vals.fastScroll = 0; NH.vals.freelook = 1
					M.safeExec("sensitivity 5"); M.safeExec("cl_rawInput 1"); M.safeExec("m_filter 0")
					M.safeExec("aimassist_enabled 1"); M.safeExec("gpad_stick_deadzone_min 0.2")
					M.safeExec("gpad_button_deadzone 0.13"); M.safeExec("gpad_menu_scroll_delay_first 420")
					M.safeExec("cl_freelook 1")
					NH.setStatus("^2Controls reset.", "^2Controles reinitialises.")
				end
			},
		}
	end

	-- 9) AUDIO & CHAT
	if cid == "audio" then
		local volFloat = NH.readFloat("snd_volume", "volFloat", (NH.vals.vol or 100) / 100)
		local vol = math.floor(volFloat * 100 + 0.5)
		local chH = NH.readInt("cg_chatHeight", "chatH", 4)
		local chT = NH.readInt("cg_chatTime", "chatT", 12000)
		return {
			{
				label = NH.tr("Master Volume (L/R) : ", "Volume Master : ") .. tostring(vol) .. "%",
				onLeft = function() local v = math.max(0, vol - 10); NH.vals.vol = v; NH.vals.volFloat = v / 100; M.safeExec("snd_volume " .. tostring(v / 100)) end,
				onRight = function() local v = math.min(100, vol + 10); NH.vals.vol = v; NH.vals.volFloat = v / 100; M.safeExec("snd_volume " .. tostring(v / 100)) end,
				action = function() local v = NH.cycleList({ 0, 25, 50, 75, 100 }, vol); NH.vals.vol = v; NH.vals.volFloat = v / 100; M.safeExec("snd_volume " .. tostring(v / 100)) end
			},
			{
				label = NH.tr("Mute / Unmute Audio", "Couper / Remettre Son"),
				action = function()
					if vol > 0 then
						NH.vals.vol = 0; NH.vals.volFloat = 0; M.safeExec("snd_volume 0")
					else
						NH.vals.vol = 80; NH.vals.volFloat = 0.8; M.safeExec("snd_volume 0.8")
					end
				end
			},
			{
				label = NH.tr("3D Spatial Audio : ", "Audio 3D Spatial : ") .. NH.onOff(NH.vals.snd3D),
				action = function()
					local nv = (NH.vals.snd3D == 1) and 0 or 1
					NH.vals.snd3D = nv; M.safeExec("snd_enable3D " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Audio Equalizer : ", "Egaliseur Audio : ") .. NH.onOff(NH.vals.sndEq),
				action = function()
					local nv = (NH.vals.sndEq == 1) and 0 or 1
					NH.vals.sndEq = nv; M.safeExec("snd_enableEq " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Reverb FX : ", "Reverberation : ") .. NH.onOff(NH.vals.sndReverb),
				action = function()
					local nv = (NH.vals.sndReverb == 1) and 0 or 1
					NH.vals.sndReverb = nv; M.safeExec("snd_enableReverb " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Footstep Sounds : ", "Bruits de Pas : ") .. NH.onOff(NH.vals.footsteps),
				action = function()
					local nv = (NH.vals.footsteps == 1) and 0 or 1
					NH.vals.footsteps = nv; M.safeExec("cg_footsteps " .. tostring(nv))
				end
			},
			{
				label = NH.tr("Chat Lines : ", "Lignes Chat : ") .. tostring(chH),
				action = function()
					local v = NH.cycleList({ 0, 4, 6, 8 }, chH)
					NH.vals.chatH = v; M.safeExec("cg_chatHeight " .. tostring(v))
				end
			},
			{
				label = NH.tr("Chat Duration : ", "Duree Chat : ") .. tostring(math.floor(chT / 1000)) .. "s",
				action = function()
					local v = NH.cycleList({ 4000, 8000, 12000, 20000 }, chT)
					NH.vals.chatT = v; M.safeExec("cg_chatTime " .. tostring(v))
				end
			},
			{
				label = NH.tr("Send Chat: ^2GG Everyone!", "Chat Rapide : ^2GG a tous !"),
				action = function()
					M.safeExec('say "^2GG ^7everyone!"')
					NH.setStatus("^2Chat sent!", "^2Message envoye !")
				end
			},
			{
				label = NH.tr("Send Chat: ^3MAXIX IW6 [beta]", "Chat Rapide : ^3MAXIX IW6 [beta]"),
				action = function()
					M.safeExec('say "^3MAXIX ULTIMATE IW6 ^7[beta]"')
					NH.setStatus("^2Chat sent!", "^2Message envoye !")
				end
			},
		}
	end

	-- 10) LOBBY & SERVER NAVIGATION
	if cid == "nav" then
		local opts = {}
		if inFront then
			opts[#opts + 1] = {
				label = NH.tr("Open Server Browser", "Ouvrir Liste Serveurs"),
				action = function()
					NH.closeMenu()
					if LUI and LUI.FlowManager then pcall(LUI.FlowManager.RequestAddMenu, nil, "menu_systemlink_join", false, 0, false) end
				end
			}
			opts[#opts + 1] = {
				label = NH.tr("Switch To Extinction", "Passer en Mode Alien"),
				action = function()
					NH.closeMenu()
					if Engine and type(Engine.SwitchToAliensMode) == "function" then
						pcall(Engine.SwitchToAliensMode)
						pcall(Engine.SetActiveMenu, ActiveMenus and ActiveMenus.Main or 1)
					end
				end
			}
			opts[#opts + 1] = {
				label = NH.tr("Open Mods Menu", "Ouvrir Menu Mods"),
				action = function()
					NH.closeMenu()
					if LUI and LUI.FlowManager then pcall(LUI.FlowManager.RequestAddMenu, nil, "mods_menu", false, 0, false) end
				end
			}
			opts[#opts + 1] = {
				label = NH.tr("Open Barracks / Stats", "Ouvrir Caserne / Stats"),
				action = function()
					NH.closeMenu()
					if LUI and LUI.FlowManager then pcall(LUI.FlowManager.RequestAddMenu, nil, "menu_stats", false, 0, false) end
				end
			}
			opts[#opts + 1] = {
				label = NH.tr("Unlock Extinction Mode", "Debloquer Mode Extinction"),
				action = function()
					M.safeExec("profile_unlockAliens")
					NH.setStatus("^2Extinction mode unlocked!", "^2Mode Extinction debloque !")
				end
			}
		else
			opts[#opts + 1] = {
				label = NH.tr("Reconnect To Server", "Reconnecter au Serveur"),
				action = function() NH.closeMenu(); M.safeExec("reconnect") end
			}
			opts[#opts + 1] = {
				label = NH.tr("Disconnect To Lobby", "Quitter vers le Lobby"),
				action = function() NH.closeMenu(); M.safeExec("disconnect") end
			}
			opts[#opts + 1] = {
				label = NH.tr("Print Server Status (Console)", "Infos Serveur (Console)"),
				action = function() M.safeExec("status"); NH.setStatus("^2Check console for status.", "^2Statut affiche en console.") end
			}
		end
		opts[#opts + 1] = {
			label = NH.tr("Restart UI (lui_restart)", "Recharger Interface LUI"),
			action = function() NH.closeMenu(); M.safeExec("lui_restart") end
		}
		opts[#opts + 1] = {
			label = NH.tr("Clear Console", "Vider la Console"),
			action = function() M.safeExec("clear"); NH.setStatus("^2Console cleared.", "^2Console videe.") end
		}
		return opts
	end

	-- 11) LIVE INFO
	if cid == "info" then
		local mapName = M.safeGetDvarString("mapname")
		if mapName == "" then mapName = "lobby" end
		local gt = M.safeGetDvarString("g_gametype")
		if gt == "" then gt = "frontend" end
		local isHost = M.safeGetDvarBool("sv_running", false)
		local roleStr = inFront and NH.tr("Lobby / Pre-Game", "Avant-Partie") or (isHost and "^2HOST (GSC Active)" or "^5NON-HOST CLIENT")
		local curFov = math.floor(NH.readFloat("cg_fov", "fov", 65) + 0.5)
		local curFps = NH.readInt("com_maxfps", "maxfps", 0)
		local curR = M.getCustomRank()
		local curP = M.prefs.customPrestige or NH.vals.prestige or 10
		return {
			{ label = NH.tr("Name: ", "Nom : ") .. curName, action = function() end },
			{ label = NH.tr("Mode: ", "Mode : ") .. roleStr, action = function() end },
			{ label = "Map : " .. mapName .. " (" .. gt .. ")", action = function() end },
			{ label = "FOV : " .. tostring(curFov) .. " | FPS Cap : " .. ((curFps == 0) and "MAX" or tostring(curFps)), action = function() end },
			{ label = NH.tr("Rank: ^3", "Rang : ^3") .. tostring((curR > 60) and curR or 60) .. "^7 | Prestige : ^3" .. tostring(curP), action = function() end },
			{ label = NH.tr("Classes: ", "Classes : ") .. (M.getActiveClassMode() ~= "" and M.getActiveClassMode() or "default"), action = function() end },
			{ label = NH.tr("Theme: ", "Theme : ") .. string.upper(M.prefs.mpTheme or "orange"), action = function() end },
			{ label = NH.tr("Language: ", "Langue : ") .. string.upper(M.getActiveLang()), action = function() end },
			{ label = NH.tr("Host Mod Menu: ^2MP & Alien GSC Ready", "Menu Host : ^2GSC MP & Alien Pret"), action = function() end },
		}
	end

	-- 12) THEMES & LANGUAGE (INSTANT LIVE UPDATE + PERMANENT SAVE!)
	local function setT(tName, label)
		M.saveCommonPrefs({ mpTheme = tName })
		NH.applyAccentTheme()
		NH.setStatus("^2Theme active & saved: " .. label, "^2Theme actif & sauvegarde : " .. label)
	end
	local curL = string.upper(M.getActiveLang())
	local curT = string.upper(M.prefs.mpTheme or "orange")
	return {
		{
			label = NH.tr("Language: English (EN)", "Langue : Anglais (EN)") .. ((curL == "EN") and "  ^2[ACTIVE]" or ""),
			action = function()
				M.saveCommonPrefs({ lang = "en" })
				NH.setStatus("^2English active & permanently saved!", "^2English active & permanently saved!")
			end
		},
		{
			label = NH.tr("Language: Francais (FR)", "Langue : Francais (FR)") .. ((curL == "FR") and "  ^2[ACTIF]" or ""),
			action = function()
				M.saveCommonPrefs({ lang = "fr" })
				NH.setStatus("^2Francais actif & sauvegarde !", "^2Francais actif & sauvegarde !")
			end
		},
		{ label = "Theme: Orange MAXIX" .. ((curT == "ORANGE") and " ^2*" or ""), action = function() setT("orange", "Orange") end },
		{ label = NH.tr("Theme: ^1Crimson Red", "Theme : ^1Rouge Crimson") .. ((curT == "CRIMSON") and " ^2*" or ""), action = function() setT("crimson", "Crimson") end },
		{ label = "Theme: ^5Cyber Cyan" .. ((curT == "CYAN") and " ^2*" or ""), action = function() setT("cyan", "Cyber Cyan") end },
		{ label = NH.tr("Theme: ^2Bio-Green Alien", "Theme : ^2Bio-Vert Alien") .. ((curT == "GREEN") and " ^2*" or ""), action = function() setT("green", "Bio-Green") end },
		{ label = NH.tr("Theme: ^6Royal Purple", "Theme : ^6Violet Royal") .. ((curT == "PURPLE") and " ^2*" or ""), action = function() setT("purple", "Purple") end },
		{ label = NH.tr("Theme: ^3Gold Tactical", "Theme : ^3Or Tactique") .. ((curT == "GOLD") and " ^2*" or ""), action = function() setT("gold", "Gold") end },
		{ label = NH.tr("Theme: Ice White", "Theme : Blanc Glace") .. ((curT == "ICE") and " ^2*" or ""), action = function() setT("ice", "Ice White") end },
		{ label = NH.tr("Theme: ^1R^2a^3i^5n^6b^1o^2w^7 RGB", "Theme : ^1A^2r^3c^5-^6e^1n^2-^3C^5i^6e^1l^7 RGB") .. ((curT == "RAINBOW") and " ^2*" or ""), action = function() setT("rainbow", "Rainbow RGB") end },
		{
			label = NH.tr("Force Save All Prefs Now", "Forcer Sauvegarde Prefs"),
			action = function()
				M.saveCommonPrefs({})
				M.safeExec("uploadStats")
				NH.setStatus("^2All preferences saved to disk!", "^2Toutes les preferences sauvegardees !")
			end
		},
	}
end

-- =========================================================================
-- 7) STATIC-STATE WIDGET BUILDERS (ZERO RUNTIME registerAnimationState!)
-- =========================================================================
function NH.safeSetText(el, str)
	if not el then return end
	local s = str or ""
	if el.__mx_text == s then return end
	el.__mx_text = s
	pcall(function() el:setText(s) end)
end

function NH.safeAnimate(el, stateName)
	if not el or not stateName then return end
	if el.__mx_state == stateName then return end
	el.__mx_state = stateName
	pcall(function() el:animateToState(stateName, 0) end)
end

function NH.mkStaticRect(id, mat, x, y, w, h, r, g, b, a)
	local img = LUI.UIImage.new()
	img.id = id
	img:registerAnimationState("default", {
		leftAnchor = true, rightAnchor = false, topAnchor = true, bottomAnchor = false,
		left = x, top = y, width = w, height = h,
		material = mat,
		red = r, green = g, blue = b, alpha = a
	})
	img:animateToState("default", 0)
	img.__mx_state = "default"
	return img
end

-- Theme-aware rect (pre-registers FULL static states for "default", optional "off", + 7 themes ONCE)
function NH.mkThemedRect(id, mat, x, y, w, h, alphaOn, withOff, initState)
	local img = LUI.UIImage.new()
	img.id = id
	local startSt = initState or (withOff and "off" or "orange")
	local initCol = M.THEME_RGB[startSt] or M.THEME_RGB.orange
	local initAlpha = (startSt == "off") and 0 or alphaOn
	img:registerAnimationState("default", {
		leftAnchor = true, rightAnchor = false, topAnchor = true, bottomAnchor = false,
		left = x, top = y, width = w, height = h,
		material = mat,
		red = initCol.r, green = initCol.g, blue = initCol.b, alpha = initAlpha
	})
	if withOff then
		img:registerAnimationState("off", {
			leftAnchor = true, rightAnchor = false, topAnchor = true, bottomAnchor = false,
			left = x, top = y, width = w, height = h,
			material = mat,
			red = 1, green = 1, blue = 1, alpha = 0
		})
	end
	for _, tk in ipairs(M.STATIC_THEME_KEYS) do
		local c = M.THEME_RGB[tk]
		img:registerAnimationState(tk, {
			leftAnchor = true, rightAnchor = false, topAnchor = true, bottomAnchor = false,
			left = x, top = y, width = w, height = h,
			material = mat,
			red = c.r, green = c.g, blue = c.b, alpha = alphaOn
		})
	end
	img:animateToState(startSt, 0)
	img.__mx_state = startSt
	return img
end

function NH.mkStaticText(id, x, y, w, h, font, r, g, b, align)
	local txt = LUI.UIText.new()
	txt.id = id
	txt:registerAnimationState("default", {
		leftAnchor = true, rightAnchor = false, topAnchor = true, bottomAnchor = false,
		left = x, top = y, width = w, height = h,
		font = font,
		red = r, green = g, blue = b, alpha = 1,
		alignment = align or (LUI.Alignment and LUI.Alignment.Left) or 0
	})
	txt:animateToState("default", 0)
	txt.__mx_state = "default"
	txt.__mx_text = ""
	txt:setText("")
	return txt
end

function NH.mkThemedText(id, x, y, w, h, font, align, initState)
	local txt = LUI.UIText.new()
	txt.id = id
	local al = align or (LUI.Alignment and LUI.Alignment.Left) or 0
	local startSt = initState or "orange"
	local initCol = M.THEME_RGB[startSt] or M.THEME_RGB.orange
	txt:registerAnimationState("default", {
		leftAnchor = true, rightAnchor = false, topAnchor = true, bottomAnchor = false,
		left = x, top = y, width = w, height = h,
		font = font,
		red = initCol.r, green = initCol.g, blue = initCol.b, alpha = 1,
		alignment = al
	})
	for _, tk in ipairs(M.STATIC_THEME_KEYS) do
		local c = M.THEME_RGB[tk]
		txt:registerAnimationState(tk, {
			leftAnchor = true, rightAnchor = false, topAnchor = true, bottomAnchor = false,
			left = x, top = y, width = w, height = h,
			font = font,
			red = c.r, green = c.g, blue = c.b, alpha = 1,
			alignment = al
		})
	end
	txt:animateToState(startSt, 0)
	txt.__mx_state = startSt
	txt.__mx_text = ""
	txt:setText("")
	return txt
end

-- ONLY calls animateToState(preRegisteredState, 0) - ZERO registerAnimationState!
function NH.applyAccentTheme()
	if not NH.open or not NH.overlay then return end
	local e = NH.elems
	if not e then return end
	local tk = NH.getActiveThemeKey()
	NH.safeAnimate(e.topLine, tk)
	NH.safeAnimate(e.divider, tk)
	NH.safeAnimate(e.footLine, tk)
	NH.safeAnimate(e.catTitle, tk)
	NH.safeAnimate(e.optTitle, tk)
	if e.catHls then
		for i = 1, 12 do
			NH.safeAnimate(e.catHls[i], (i == NH.catIdx) and tk or "off")
		end
	end
	if e.optHls then
		for j = 1, 12 do
			NH.safeAnimate(e.optHls[j], (j == NH.optIdx) and tk or "off")
		end
	end
end

-- ONLY updates dirty text & switches pre-registered static states (0ms) - ZERO registerAnimationState!
function NH.redraw()
	if not NH.open or not NH.overlay then return end
	local e = NH.elems
	if not e then return end
	local cats = NH.getCategories()
	local opts = NH.getOptions()

	if NH.catIdx < 1 then NH.catIdx = #cats end
	if NH.catIdx > #cats then NH.catIdx = 1 end
	if NH.optIdx < 1 then NH.optIdx = #opts end
	if NH.optIdx > #opts then NH.optIdx = 1 end

	local curName = M.safeGetDvarString("name")
	if curName == "" then curName = "Player" end
	local modeTag = M.isInFrontendSafe() and NH.tr("^2[PRE-GAME]", "^2[AVANT-PARTIE]") or NH.tr("^5[SERVER]", "^5[SERVEUR]")

	NH.safeSetText(e.brand, "^3M^7 MAXIX  ^3//^7  NON-HOST  ^3beta   " .. modeTag)
	NH.safeSetText(e.namePreview, NH.tr("Name: ", "Nom: ") .. curName)
	NH.safeSetText(e.catTitle, NH.tr("SECTORS (12)", "SECTEURS (12)"))
	NH.safeSetText(e.optTitle, NH.subPage == "name_studio" and NH.tr("LETTER STUDIO", "EDITEUR LETTRES") or NH.tr(cats[NH.catIdx].en, cats[NH.catIdx].fr))

	for i = 1, 12 do
		if e.catRows[i] then
			NH.safeSetText(e.catRows[i], cats[i] and NH.tr(cats[i].en, cats[i].fr) or "")
		end
	end

	for j = 1, 12 do
		if e.optRows[j] then
			NH.safeSetText(e.optRows[j], opts[j] and opts[j].label or "")
		end
	end

	local st = NH.statusMsg
	if st == "" then
		st = NH.tr("Ready - Press A/Enter to select | L/R to adjust or switch tab", "Pret - A/Entree valider | G/D regler ou changer onglet")
	end
	NH.safeSetText(e.status, st)
	NH.safeSetText(e.controls, NH.tr(
		"^3F5^7/^3LB+RB^7 OPEN  |  ^3UP/DN^7 ITEM  |  ^3L/R^7 TAB/VAL  |  ^3A/ENT^7 OK  |  ^3B/ESC^7 CLOSE",
		"^3F5^7/^3LB+RB^7 OUVRIR  |  ^3H/B^7 OPT  |  ^3G/D^7 TAB/VAL  |  ^3A/ENT^7 OK  |  ^3B/ECHAP^7 FERMER"
	))

	NH.applyAccentTheme()
end

function NH.handleButton(btn)
	if not NH.open or not NH.overlay then return end
	local opts = NH.getOptions()
	local curOpt = opts[NH.optIdx]

	if btn == "up" then
		NH.optIdx = NH.optIdx - 1
		if NH.optIdx < 1 then NH.optIdx = #opts end
		NH.redraw()
	elseif btn == "down" then
		NH.optIdx = NH.optIdx + 1
		if NH.optIdx > #opts then NH.optIdx = 1 end
		NH.redraw()
	elseif btn == "left" then
		if curOpt and type(curOpt.onLeft) == "function" then
			pcall(curOpt.onLeft)
		elseif NH.subPage == nil then
			local cats = NH.getCategories()
			NH.catIdx = NH.catIdx - 1
			if NH.catIdx < 1 then NH.catIdx = #cats end
			NH.optIdx = 1
		end
		NH.redraw()
	elseif btn == "right" then
		if curOpt and type(curOpt.onRight) == "function" then
			pcall(curOpt.onRight)
		elseif NH.subPage == nil then
			local cats = NH.getCategories()
			NH.catIdx = NH.catIdx + 1
			if NH.catIdx > #cats then NH.catIdx = 1 end
			NH.optIdx = 1
		end
		NH.redraw()
	elseif btn == "shoulderl" then
		if NH.subPage == nil then
			local cats = NH.getCategories()
			NH.catIdx = NH.catIdx - 1
			if NH.catIdx < 1 then NH.catIdx = #cats end
			NH.optIdx = 1
			NH.redraw()
		end
	elseif btn == "shoulderr" then
		if NH.subPage == nil then
			local cats = NH.getCategories()
			NH.catIdx = NH.catIdx + 1
			if NH.catIdx > #cats then NH.catIdx = 1 end
			NH.optIdx = 1
			NH.redraw()
		end
	elseif btn == "primary" then
		if curOpt and type(curOpt.action) == "function" then
			pcall(curOpt.action)
			if NH.open and NH.overlay then
				NH.redraw()
			end
		end
	elseif btn == "secondary" then
		if NH.subPage ~= nil then
			NH.subPage = nil
			NH.optIdx = 1
			NH.redraw()
		else
			NH.closeMenu()
		end
	end
end

function NH.buildOverlay()
	local font = M.getSafeFont()
	local bfont = M.getSafeBoldFont()
	local whiteMat = RegisterMaterial("white")
	local initTk = NH.getActiveThemeKey()

	local x0, y0 = 64, 68
	local panelW, sideW = 556, 158
	local headerH, bodyH, footerH = 44, 290, 48
	local totalH = headerH + bodyH + footerH
	local bodyY = y0 + headerH
	local listTop = bodyY + 26
	local rowH = 21
	local footerY = bodyY + bodyH

	local root = LUI.UIElement.new()
	root.id = "maxix_nonhost_overlay"
	root:registerAnimationState("default", {
		leftAnchor = true, rightAnchor = true, topAnchor = true, bottomAnchor = true,
		left = 0, right = 0, top = 0, bottom = 0, alpha = 1
	})
	root:animateToState("default", 0)
	root:setPriority(9999)

	local e = { catRows = {}, optRows = {}, catHls = {}, optHls = {} }
	e.panel    = NH.mkStaticRect("mx_bg", whiteMat, x0, y0, panelW, totalH, 0.015, 0.022, 0.036, 0.93)
	e.header   = NH.mkStaticRect("mx_hdr", whiteMat, x0, y0 + 2, panelW, headerH - 2, 0.032, 0.048, 0.078, 0.96)
	e.topLine  = NH.mkThemedRect("mx_top", whiteMat, x0, y0, panelW, 3, 1.0, false, initTk)
	e.divider  = NH.mkThemedRect("mx_div", whiteMat, x0 + sideW, bodyY, 2, bodyH, 0.85, false, initTk)
	e.footLine = NH.mkThemedRect("mx_flt", whiteMat, x0, footerY, panelW, 2, 0.75, false, initTk)

	root:addElement(e.panel)
	root:addElement(e.header)
	root:addElement(e.topLine)
	root:addElement(e.divider)
	root:addElement(e.footLine)

	-- 12 static themed category highlights + 12 static themed option highlights (live theme & rainbow!)
	for i = 1, 12 do
		local st = (i == NH.catIdx) and initTk or "off"
		e.catHls[i] = NH.mkThemedRect("mx_chl_" .. i, whiteMat, x0 + 8, listTop + (i - 1) * rowH, sideW - 16, rowH - 2, 0.36, true, st)
		root:addElement(e.catHls[i])
	end
	for j = 1, 12 do
		local st = (j == NH.optIdx) and initTk or "off"
		e.optHls[j] = NH.mkThemedRect("mx_ohl_" .. j, whiteMat, x0 + sideW + 8, listTop + (j - 1) * rowH, (panelW - sideW) - 16, rowH - 2, 0.32, true, st)
		root:addElement(e.optHls[j])
	end

	e.brand       = NH.mkStaticText("mx_brand", x0 + 12, y0 + 6, panelW - 24, 18, bfont, 0.96, 0.98, 1.0)
	e.namePreview = NH.mkStaticText("mx_namep", x0 + 12, y0 + 24, panelW - 24, 15, font, 0.82, 0.90, 0.98)
	e.catTitle    = NH.mkThemedText("mx_ctit", x0 + 12, bodyY + 5, sideW - 20, 16, bfont, nil, initTk)
	e.optTitle    = NH.mkThemedText("mx_otit", x0 + sideW + 14, bodyY + 5, (panelW - sideW) - 24, 16, bfont, nil, initTk)
	e.status      = NH.mkStaticText("mx_stat", x0 + 12, footerY + 6, panelW - 24, 16, font, 0.78, 0.92, 1.0)
	e.controls    = NH.mkStaticText("mx_ctrl", x0 + 12, footerY + 25, panelW - 24, 14, font, 0.80, 0.86, 0.92)

	root:addElement(e.brand)
	root:addElement(e.namePreview)
	root:addElement(e.catTitle)
	root:addElement(e.optTitle)
	root:addElement(e.status)
	root:addElement(e.controls)

	for i = 1, 12 do
		e.catRows[i] = NH.mkStaticText("mx_c_" .. i, x0 + 12, listTop + (i - 1) * rowH + 2, sideW - 24, 16, font, 0.92, 0.95, 0.98)
		root:addElement(e.catRows[i])
	end
	for j = 1, 12 do
		e.optRows[j] = NH.mkStaticText("mx_o_" .. j, x0 + sideW + 14, listTop + (j - 1) * rowH + 2, (panelW - sideW) - 28, 16, font, 0.95, 0.97, 1.0)
		root:addElement(e.optRows[j])
	end

	root:registerEventHandler("menu_close", function()
		if NH.overlay == root then
			NH.open = false
			NH.busy = false
			NH.subPage = nil
			NH.overlay = nil
			NH.elems = {}
		end
	end)

	root:registerEventHandler("text_input_complete", function(_, ev)
		if NH.overlay ~= root or not NH.open then return end
		if ev and type(ev.text) == "string" and ev.text ~= "" then
			M.applyPlayerName(ev.text)
			NH.setStatus("^2Custom Name saved: ^7" .. ev.text, "^2Pseudo sauvegarde : ^7" .. ev.text)
			NH.redraw()
		end
	end)

	root:registerEventHandler("gamepad_button", function(_, ev)
		if not NH.open or NH.overlay ~= root or not ev then
			return false
		end
		if not ev.down then
			return true
		end
		if NH.busy then
			return true
		end
		NH.busy = true
		pcall(NH.handleButton, ev.button)
		NH.busy = false
		return true
	end)

	NH.elems = e
	NH.overlay = root
	return root
end

function NH.closeMenu()
	if not NH.open then return end
	local ov = NH.overlay
	NH.open = false
	NH.busy = false
	NH.subPage = nil
	NH.overlay = nil
	NH.elems = {}
	if LUI and LUI.FlowManager then
		if ov and type(LUI.FlowManager.RequestLeaveMenu) == "function" then
			pcall(LUI.FlowManager.RequestLeaveMenu, ov)
		elseif type(LUI.FlowManager.RequestLeaveMenuByName) == "function" then
			pcall(LUI.FlowManager.RequestLeaveMenuByName, "maxix_nonhost")
		end
	elseif ov and ov.close then
		pcall(function() ov:close() end)
	end
end

function NH.openMenu()
	if NH.open then
		NH.closeMenu()
		return
	end
	NH.open = true
	NH.busy = false
	NH.subPage = nil
	NH.statusMsg = ""
	if LUI and LUI.FlowManager and type(LUI.FlowManager.RequestAddMenu) == "function" then
		local ok = pcall(LUI.FlowManager.RequestAddMenu, nil, "maxix_nonhost", false, 0, false)
		if ok then return end
	end
	if NH.root and type(NH.root.addElement) == "function" then
		local ov = NH.buildOverlay()
		NH.root:addElement(ov)
		NH.redraw()
	end
end

-- Register as a native pure-UIElement LUI menu type
if LUI and LUI.MenuBuilder and LUI.MenuBuilder.m_types then
	LUI.MenuBuilder.m_types["maxix_nonhost"] = function()
		NH.open = true
		NH.busy = false
		local ov = NH.buildOverlay()
		NH.redraw()
		return ov
	end
end

-- Attach delayed F5 bind, controller combo watcher (LB+RB / LT+UP), subtle corner badge & rainbow tick
function M.attachToLuiRoot(root)
	if not root or M.hooked.roots[root] then return end
	M.hooked.roots[root] = true
	NH.root = root
	NH.boundF5 = false
	NH.bootTicks = 0
	NH.lastToggleReq = M.safeGetDvarString("maxix_nh_req")

	-- Subtle non-intrusive hint badge in Frontend
	if M.isInFrontendSafe() and type(root.addElement) == "function" then
		pcall(function()
			local badge = NH.mkStaticText("mx_hint_badge", 18, 12, 360, 15, M.getSafeFont(), 0.90, 0.95, 1.0)
			badge:setPriority(9000)
			NH.safeSetText(badge, "^3MAXIX NON-HOST [beta]^7  |  ^3F5^7 / ^3LB+RB^7")
			root:addElement(badge)
			NH.hintBadge = badge
		end)
	end

	-- Controller combo listener (LB + RB OR LT + D-Pad Up) on UIRoot
	pcall(function()
		local origHandler = root.m_eventHandlers and root.m_eventHandlers["gamepad_button"]
		root:registerEventHandler("gamepad_button", function(el, ev)
			if ev and ev.button then
				NH.held[ev.button] = (ev.down == true)
				if ev.down and not NH.open then
					local lbRb = (NH.held["shoulderl"] and ev.button == "shoulderr") or (NH.held["shoulderr"] and ev.button == "shoulderl")
					local ltUp = (NH.held["left_trigger"] and ev.button == "up")
					if lbRb or ltUp then
						NH.held = {}
						NH.openMenu()
						return true
					end
				end
			end
			if type(origHandler) == "function" then
				return origHandler(el, ev)
			end
			if el and type(el.dispatchEventToChildren) == "function" then
				return el:dispatchEventToChildren(ev)
			end
			return false
		end)
	end)

	-- 250ms lightweight timer: delays F5 bind until after boot, then watches F5 + Rainbow theme
	if LUI and LUI.UITimer and type(LUI.UITimer.new) == "function" then
		pcall(function()
			local tmr = LUI.UITimer.new(250, { name = "maxix_nh_tick" }, nil, false, root, false)
			tmr.id = "maxix_nh_timer"
			root:registerEventHandler("maxix_nh_tick", function()
				if not NH.boundF5 then
					NH.bootTicks = NH.bootTicks + 1
					if NH.bootTicks >= 4 then
						NH.boundF5 = true
						M.safeExec('bind F5 "toggle maxix_nh_req 0 1"')
						NH.lastToggleReq = M.safeGetDvarString("maxix_nh_req")
					end
					return
				end
				local req = M.safeGetDvarString("maxix_nh_req")
				if req ~= "" and req ~= NH.lastToggleReq then
					NH.lastToggleReq = req
					NH.openMenu()
				end
				if NH.open and NH.overlay and NH.isRainbowActive() then
					NH.rainbowStep = (NH.rainbowStep % #M.RAINBOW_THEME_SEQ) + 1
					NH.applyAccentTheme()
				end
			end)
			root:addElement(tmr)
		end)
	end
end

function M.tryAttachRoot()
	local r = nil
	if Engine and type(Engine.GetLuiRoot) == "function" then
		local ok, res = pcall(Engine.GetLuiRoot)
		if ok and res then r = res end
	end
	if not r and LUI and LUI.roots then
		r = LUI.roots.UIRoot0 or LUI.roots.UIRootFull
	end
	if r then
		pcall(M.attachToLuiRoot, r)
	end
end

pcall(M.tryAttachRoot)

if LUI and LUI.UIRoot and type(LUI.UIRoot.new) == "function" and not M.hooked.uiRootNew then
	M.hooked.uiRootNew = true
	local orig_UIRootNew = LUI.UIRoot.new
	LUI.UIRoot.new = function(...)
		local r = orig_UIRootNew(...)
		pcall(M.attachToLuiRoot, r)
		return r
	end
end

if LUI and LUI.FlowManager and type(LUI.FlowManager.RequestAddMenu) == "function" and not M.hooked.flowReqAdd then
	M.hooked.flowReqAdd = true
	local orig_ReqAdd = LUI.FlowManager.RequestAddMenu
	LUI.FlowManager.RequestAddMenu = function(...)
		pcall(M.tryAttachRoot)
		return orig_ReqAdd(...)
	end
end
