-- =========================================================================
-- FentebraOT - Comando !caza para recibir la EXP acumulada de Caza Offline
-- Entrega todas las recompensas pendientes ('ready' reclamadas en la app
-- y 'completed' terminadas al 100%) de forma nativa con player:addExperience.
-- =========================================================================

local idleHuntClaim = TalkAction("!caza")

local function formatNumber(n)
	local s = tostring(math.floor(tonumber(n) or 0))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return formatted:gsub("^,", "")
end

function idleHuntClaim.onSay(player, words, param)
	local guid = player:getGuid()
	local now = os.time()
	local worldFilter = ""
	if configKeys and configKeys.WORLD_ID and configManager and configManager.getNumber then
		local wid = configManager.getNumber(configKeys.WORLD_ID)
		if wid and wid > 0 then
			worldFilter = " AND `world_id` = " .. tonumber(wid)
		end
	end

	-- Marcar como completed cualquier caza ya vencida
	db.query(string.format(
		"UPDATE `idle_hunts` SET `status` = 'completed' WHERE `player_id` = %d%s AND `status` = 'running' AND `ends_at` <= %d",
		guid,
		worldFilter,
		now
	))

	local query = string.format(
		"SELECT `id`, `monster_name`, `reward_exp` "
			.. "FROM `idle_hunts` "
			.. "WHERE `player_id` = %d%s AND `status` IN ('ready', 'completed') AND `reward_exp` > 0 "
			.. "ORDER BY `id` ASC",
		guid,
		worldFilter
	)
	local res = db.storeQuery(query)
	if not res then
		player:sendTextMessage(
			MESSAGE_EVENT_ADVANCE,
			"[Caza Offline] No tienes recompensas pendientes por reclamar. Inicia una caza desde la app Fentebra Master."
		)
		return true
	end

	local ids = {}
	local totalExp = 0
	local count = 0
	repeat
		local id = Result.getNumber(res, "id")
		local exp = Result.getNumber(res, "reward_exp")
		if id > 0 and exp > 0 then
			table.insert(ids, tostring(id))
			totalExp = totalExp + exp
			count = count + 1
		end
	until not Result.next(res)
	Result.free(res)

	if count == 0 or totalExp <= 0 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Caza Offline] No tienes recompensas pendientes por reclamar.")
		return true
	end

	db.query(string.format(
		"UPDATE `idle_hunts` SET `status` = 'claimed', `claimed_exp` = `reward_exp`, `claimed_at` = %d WHERE `id` IN (%s)",
		now,
		table.concat(ids, ",")
	))

	player:addExperience(totalExp, true)
	player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)

	local label = (count == 1) and "caza offline" or "cazas offline"
	player:sendTextMessage(
		MESSAGE_EVENT_ADVANCE,
		string.format("[Caza Offline] ¡Reclamaste +%s de experiencia de %d %s!", formatNumber(totalExp), count, label)
	)
	return true
end

idleHuntClaim:groupType("normal")
idleHuntClaim:register()
