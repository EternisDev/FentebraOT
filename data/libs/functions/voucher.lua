-- FentebraOT - Sistema de Vouchers
-- Voucher de bienvenida (nuevo jugador elige exp/skill/loot) y voucher de fin de semana
-- (viernes=exp, sabado=skill, domingo=loot, se entrega pausado y solo se puede activar ese dia).
-- Estado persistido en player:kv():scoped("voucher"):get("state") como tabla:
-- { status = "none"|"available"|"active"|"paused"|"done", type, source, activated,
--   expiresAt, remaining, grantDate, reminderAt }

Voucher = {}

Voucher.Config = {
	Duration = 5 * 60 * 60, -- 5 hours
	ReminderInterval = 5 * 60, -- 5 minutes
	AutoOpenDelay = 30 * 1000, -- ms
}

Voucher.Types = {
	exp = { name = "Experiencia", bonus = "+10%", multiplier = 1.10 },
	skill = { name = "Skill", bonus = "+15%", multiplier = 1.15 },
	loot = { name = "Loot", bonus = "+25%", multiplier = 1.25 },
}

Voucher.ChoiceOrder = { "exp", "skill", "loot" }

local function voucherKV(player)
	return player:kv():scoped("voucher")
end

local function todayStr()
	return os.date("%Y-%m-%d")
end

local function formatDuration(seconds)
	seconds = math.max(0, math.floor(seconds))
	local hours = math.floor(seconds / 3600)
	local minutes = math.floor((seconds % 3600) / 60)
	if hours > 0 and minutes > 0 then
		return string.format("%d horas y %d minutos", hours, minutes)
	elseif hours > 0 then
		return string.format("%d horas", hours)
	else
		return string.format("%d minutos", math.max(minutes, 1))
	end
end

function Voucher.getState(player)
	local state = voucherKV(player):get("state")
	if type(state) ~= "table" then
		state = {}
	end
	if not state.status then
		state.status = "none"
	end
	if state.status == "active" and (tonumber(state.expiresAt) or 0) <= os.time() then
		state.status = "done"
		voucherKV(player):set("state", state)
	end
	return state
end

local function setState(player, state)
	voucherKV(player):set("state", state)
end

function Voucher.getMultiplier(player, kind)
	local state = Voucher.getState(player)
	if state.status ~= "active" or state.type ~= kind then
		return 1
	end
	local voucherType = Voucher.Types[kind]
	return voucherType and voucherType.multiplier or 1
end

function Voucher.markAvailable(player)
	local state = Voucher.getState(player)
	if state.status == "none" then
		state.status = "available"
		state.reminderAt = os.time()
		setState(player, state)
	end
end

function Voucher.activate(player, kind, source)
	local voucherType = Voucher.Types[kind]
	if not voucherType then
		return false
	end

	local now = os.time()
	local state = Voucher.getState(player)
	state.status = "active"
	state.type = kind
	state.source = source or state.source or "manual"
	state.activated = true
	state.expiresAt = now + Voucher.Config.Duration
	state.remaining = 0
	state.reminderAt = 0
	setState(player, state)

	player:sendTextMessage(
		MESSAGE_EVENT_ADVANCE,
		string.format(
			"[Voucher] Voucher activado: %s %s por %s. Usa !voucher off para pausar el tiempo.",
			voucherType.name,
			voucherType.bonus,
			formatDuration(Voucher.Config.Duration)
		)
	)
	player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	return true
end

function Voucher.pause(player)
	local state = Voucher.getState(player)
	if state.status == "paused" then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Tu voucher ya esta pausado.")
		return false
	end
	if state.status ~= "active" then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] No tienes un voucher activo para pausar.")
		return false
	end

	local remaining = (tonumber(state.expiresAt) or 0) - os.time()
	if remaining <= 0 then
		state.status = "done"
		setState(player, state)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Tu voucher acaba de expirar.")
		return false
	end

	state.status = "paused"
	state.remaining = remaining
	state.expiresAt = 0
	setState(player, state)
	player:sendTextMessage(
		MESSAGE_EVENT_ADVANCE,
		string.format("[Voucher] Voucher pausado. Te quedan %s. Usa !voucher on para reactivarlo.", formatDuration(remaining))
	)
	return true
end

function Voucher.resume(player)
	local state = Voucher.getState(player)
	if state.status == "active" then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Tu voucher ya esta activo.")
		return false
	end
	if state.status == "available" then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Primero elige tu recompensa usando !voucher.")
		return false
	end
	if state.status ~= "paused" then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] No tienes voucher para activar.")
		return false
	end

	local now = os.time()
	if not state.activated then
		-- Voucher de fin de semana esperando activacion: solo vale el dia del regalo
		if state.source == "weekend" and state.grantDate ~= todayStr() then
			state.status = "done"
			setState(player, state)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Tu voucher de fin de semana ya no esta disponible, era solo por un dia.")
			return false
		end
		state.status = "active"
		state.activated = true
		state.expiresAt = now + Voucher.Config.Duration
		state.remaining = 0
	else
		local remaining = tonumber(state.remaining) or 0
		if remaining <= 0 then
			state.status = "done"
			setState(player, state)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Tu voucher ya no tiene tiempo restante.")
			return false
		end
		state.status = "active"
		state.expiresAt = now + remaining
		state.remaining = 0
	end
	setState(player, state)

	local voucherType = Voucher.Types[state.type] or { name = "desconocido", bonus = "" }
	player:sendTextMessage(
		MESSAGE_EVENT_ADVANCE,
		string.format("[Voucher] Voucher activado: %s %s. Usa !voucher off para pausar.", voucherType.name, voucherType.bonus)
	)
	return true
end

function Voucher.open(player)
	local state = Voucher.getState(player)
	local voucherType = Voucher.Types[state.type]
	local typeName = voucherType and string.format("%s %s", voucherType.name, voucherType.bonus) or ""

	if state.status == "available" then
		Voucher.sendChoiceModal(player)
	elseif state.status == "active" then
		local left = (tonumber(state.expiresAt) or 0) - os.time()
		player:sendTextMessage(
			MESSAGE_EVENT_ADVANCE,
			string.format("[Voucher] Tu voucher de %s esta activo. Tiempo restante: %s. Usa !voucher off para pausarlo.", typeName, formatDuration(left))
		)
	elseif state.status == "paused" then
		if state.source == "weekend" and not state.activated then
			player:sendTextMessage(
				MESSAGE_EVENT_ADVANCE,
				string.format("[Voucher] Tienes un voucher de fin de semana (%s) pendiente de activar. Usa !voucher on antes de que termine el dia.", typeName)
			)
		else
			local left = tonumber(state.remaining) or 0
			player:sendTextMessage(
				MESSAGE_EVENT_ADVANCE,
				string.format("[Voucher] Tu voucher de %s esta pausado. Te quedan %s. Usa !voucher on para reactivarlo.", typeName, formatDuration(left))
			)
		end
	else
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] No tienes voucher para reclamar.")
	end
end

function Voucher.sendChoiceModal(player)
	local modal = ModalWindow({
		title = "Voucher de Bienvenida",
		message = "Has ganado un voucher. Elige una recompensa que durara 5 horas y presiona Activar.",
	})

	for _, kind in ipairs(Voucher.ChoiceOrder) do
		local voucherType = Voucher.Types[kind]
		modal:addChoice(string.format("%s %s", voucherType.name, voucherType.bonus))
	end

	modal:addButton("Activar", function(p, button, choice)
		local kind = Voucher.ChoiceOrder[choice and choice.id or 0]
		if not kind then
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Primero debes seleccionar una recompensa en la ventana.")
			return
		end
		local state = Voucher.getState(p)
		if state.status ~= "available" then
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Ya no tienes un voucher disponible.")
			return
		end
		Voucher.activate(p, kind, "starter")
	end)

	modal:addButton("Cancelar", function(p)
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Voucher guardado. Cuando quieras reclamarlo usa !voucher.")
	end)

	modal:setDefaultEnterButton(1)
	modal:setDefaultEscapeButton(2)
	modal:sendToPlayer(player)
end

function Voucher.weekendType()
	local weekday = tonumber(os.date("%w")) -- 0 = domingo, 5 = viernes, 6 = sabado
	if weekday == 5 then
		return "exp"
	elseif weekday == 6 then
		return "skill"
	elseif weekday == 0 then
		return "loot"
	end
	return nil
end

function Voucher.ensureWeekendGrant(player)
	local kind = Voucher.weekendType()
	if not kind then
		return
	end

	local today = todayStr()
	local state = Voucher.getState(player)
	if state.source == "weekend" and state.grantDate == today then
		return
	end
	if state.status ~= "none" and state.status ~= "done" then
		return
	end

	local voucherType = Voucher.Types[kind]
	state.status = "paused"
	state.type = kind
	state.source = "weekend"
	state.grantDate = today
	state.activated = false
	state.expiresAt = 0
	state.remaining = Voucher.Config.Duration
	state.reminderAt = os.time()
	setState(player, state)

	player:sendTextMessage(
		MESSAGE_EVENT_ADVANCE,
		string.format(
			"[Voucher] Voucher de fin de semana: hoy toca %s %s. Usa !voucher on para activarlo antes de que termine el dia.",
			voucherType.name,
			voucherType.bonus
		)
	)
end

function Voucher.tick(player)
	Voucher.ensureWeekendGrant(player)

	local now = os.time()
	local raw = voucherKV(player):get("state")
	if type(raw) == "table" and raw.status == "active" and (tonumber(raw.expiresAt) or 0) <= now then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Tu voucher ha expirado.")
	end

	local state = Voucher.getState(player)
	if state.status == "paused" and state.source == "weekend" and not state.activated and state.grantDate ~= todayStr() then
		state.status = "done"
		setState(player, state)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Perdiste tu voucher de fin de semana, solo era valido ese dia.")
		return
	end

	local pendingWeekend = state.status == "paused" and state.source == "weekend" and not state.activated
	local unclaimed = state.status == "available"
	if (pendingWeekend or unclaimed) and now - (tonumber(state.reminderAt) or 0) >= Voucher.Config.ReminderInterval then
		state.reminderAt = now
		setState(player, state)
		if unclaimed then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Tienes un voucher por reclamar. Usa !voucher para abrirlo.")
		else
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Tienes un voucher de fin de semana sin activar. Usa !voucher on antes de que termine el dia.")
		end
	end
end
