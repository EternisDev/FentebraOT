-- FentebraOT - Tick del sistema de vouchers
-- Cada 60 segundos: entrega el voucher de fin de semana a los jugadores online,
-- expira vouchers vencidos y envia los recordatorios cada 5 minutos.

local voucherTick = GlobalEvent("VoucherTick")

function voucherTick.onThink(interval, lastExecution)
	for _, player in ipairs(Game.getPlayers()) do
		Voucher.tick(player)
	end
	return true
end

voucherTick:interval(60000)
voucherTick:register()
