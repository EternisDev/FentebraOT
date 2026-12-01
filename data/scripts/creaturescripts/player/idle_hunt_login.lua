-- =========================================================================
-- FentebraOT - Sistema de Caza Offline (Idle Hunting) - Aviso al Login
-- Comportamiento (Multi-Mundo + Recompensas con !caza):
--   1. Si el jugador entra ANTES de terminar una caza 'running' (Opción B),
--      la finaliza proporcionalmente y guarda la EXP ganada en estado 'ready'.
--   2. Si una caza 'running' ya cumplió su tiempo, la marca como 'completed'.
--   3. CADA VEZ que el jugador se conecta y tiene recompensas pendientes
--      ('ready' o 'completed'), le muestra un mensaje recordándole usar !caza
--      (y que también puede reclamar/gestionar desde la app).
-- =========================================================================

local idleHuntLogin = CreatureEvent("FentebraIdleHuntLogin")

local function formatNumber(n)
	local s = tostring(math.floor(tonumber(n) or 0))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return formatted:gsub("^,", "")
end

function idleHuntLogin.onLogin(player)
	if player:getGroup():getId() ~= 1 then
		return true
	end

	local guid = player:getGuid()
	local now = os.time()
	local worldFilter = ""
	if configKeys and configKeys.WORLD_ID and configManager and configManager.getNumber then
		local wid = configManager.getNumber(configKeys.WORLD_ID)
		if wid and wid > 0 then
			worldFilter = " AND `world_id` = " .. tonumber(wid)
		end
	end

	-- 1. Si hay una caza 'running' activa al conectar, finalizarla (100% si venció o proporcional Opción B)
	local runQuery = string.format(
		"SELECT `id`, `monster_name`, `started_at`, `ends_at`, `reward_exp` "
			.. "FROM `idle_hunts` "
			.. "WHERE `player_id` = %d%s AND `status` = 'running' "
			.. "ORDER BY `id` DESC LIMIT 1",
		guid,
		worldFilter
	)
	local runRes = db.storeQuery(runQuery)
	if runRes then
		local huntId = Result.getNumber(runRes, "id")
		local monsterName = Result.getString(runRes, "monster_name")
		local startedAt = Result.getNumber(runRes, "started_at")
		local endsAt = Result.getNumber(runRes, "ends_at")
		local rewardExp = Result.getNumber(runRes, "reward_exp")
		Result.free(runRes)

		if now >= endsAt then
			db.query(string.format("UPDATE `idle_hunts` SET `status` = 'completed' WHERE `id` = %d", huntId))
		else
			local totalDuration = math.max(1, endsAt - startedAt)
			local elapsed = math.max(0, math.min(totalDuration, now - startedAt))
			local ratio = elapsed / totalDuration
			local pct = math.floor(ratio * 100)
			local earnedExp = math.floor(rewardExp * ratio)

			if earnedExp > 0 then
				db.query(string.format(
					"UPDATE `idle_hunts` SET `status` = 'ready', `reward_exp` = %d, `ends_at` = %d WHERE `id` = %d",
					earnedExp,
					now,
					huntId
				))
				player:sendTextMessage(
					MESSAGE_EVENT_ADVANCE,
					string.format(
						"[Caza Offline] Entraste antes de finalizar tu caza de %s (%d%%). Se guardaron %s EXP proporcionales en tus recompensas.",
						monsterName,
						pct,
						formatNumber(earnedExp)
					)
				)
			else
				db.query(string.format(
					"UPDATE `idle_hunts` SET `status` = 'cancelled', `ends_at` = %d WHERE `id` = %d",
					now,
					huntId
				))
			end
		end
	end

	-- 2. Revisar TODAS las recompensas pendientes ('ready' o 'completed') y avisar CADA VEZ que conecte
	local pendQuery = string.format(
		"SELECT COUNT(*) AS cnt, COALESCE(SUM(`reward_exp`), 0) AS total_exp "
			.. "FROM `idle_hunts` "
			.. "WHERE `player_id` = %d%s AND `status` IN ('ready', 'completed') AND `reward_exp` > 0",
		guid,
		worldFilter
	)
	local pendRes = db.storeQuery(pendQuery)
	if pendRes then
		local count = Result.getNumber(pendRes, "cnt")
		local totalExp = Result.getNumber(pendRes, "total_exp")
		Result.free(pendRes)

		if count > 0 and totalExp > 0 then
			local label = (count == 1) and "recompensa" or "recompensas"
			player:sendTextMessage(
				MESSAGE_EVENT_ADVANCE,
				string.format(
					"[Caza Offline] Tienes %d %s pendiente%s por reclamar (+%s EXP). Escribe !caza para recibir tu experiencia.",
					count,
					label,
					(count == 1) and "" or "s",
					formatNumber(totalExp)
				)
			)
		end
	end

	return true
end

idleHuntLogin:register()
