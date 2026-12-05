-- FentebraOT - Comando !voucher para el sistema de vouchers
-- !voucher        -> abre el modal si hay voucher por reclamar / muestra estado
-- !voucher on     -> activa o reanuda el bono (el tiempo queda pausado mientras este off)
-- !voucher off    -> pausa el bono y congela el tiempo restante

local voucherTalk = TalkAction("!voucher")

function voucherTalk.onSay(player, words, param)
	param = tostring(param or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if param == "on" then
		Voucher.resume(player)
	elseif param == "off" then
		Voucher.pause(player)
	else
		Voucher.open(player)
	end
	return true
end

voucherTalk:groupType("normal")
voucherTalk:register()
