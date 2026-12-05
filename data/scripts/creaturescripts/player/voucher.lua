-- FentebraOT - Voucher de bienvenida para nuevos jugadores
-- En el primer login se marca el voucher como disponible y a los 30 segundos
-- se abre el modal automaticamente para elegir la recompensa.
-- En cada login tambien se encarga del voucher de fin de semana.

local voucherLogin = CreatureEvent("VoucherLogin")

local function openWelcomeVoucher(playerId)
	local player = Player(playerId)
	if not player then
		return
	end

	local state = Voucher.getState(player)
	if state.status ~= "available" then
		return
	end

	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Voucher] Tienes un voucher de bienvenida. Elige tu recompensa.")
	Voucher.sendChoiceModal(player)
end

function voucherLogin.onLogin(player)
	if player:getLastLoginSaved() == 0 then
		Voucher.markAvailable(player)
		addEvent(openWelcomeVoucher, Voucher.Config.AutoOpenDelay, player:getId())
	else
		Voucher.ensureWeekendGrant(player)
	end
	return true
end

voucherLogin:register()
