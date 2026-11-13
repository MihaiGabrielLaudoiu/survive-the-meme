--!strict
-- Pases y productos de Robux. id = 0 significa que aún no está creado en el Creator Dashboard:
-- el cliente no muestra el botón y el servidor lo ignora. Al crearlo, pegar aquí su id.
-- Nada de azar de pago: todo lo que se compra es exactamente lo que dice (público infantil).
export type Item = {
	key: string,
	id: number,
	name: string,
	price: number, -- precio sugerido en Robux (el real lo fija el Creator Dashboard)
	icon: string,
	desc: string,
	coins: number?,
}

local Monetization = {}

Monetization.Passes = {
	{ key = "DoubleCoins", id = 0, name = "x2 Monedas", price = 199, icon = "💰", desc = "Ganas el doble de monedas para siempre." },
	{ key = "VIP", id = 0, name = "VIP", price = 249, icon = "👑", desc = "Etiqueta VIP sobre tu cabeza y +25% de monedas." },
	{ key = "Invoker", id = 0, name = "Invocador", price = 149, icon = "✍️", desc = "El doble de probabilidad de escribir el próximo meme." },
} :: { Item }

Monetization.Products = {
	{ key = "Revive", id = 0, name = "Revivir", price = 25, icon = "💖", desc = "Vuelves a la ronda con la vida llena." },
	{ key = "NextInvoker", id = 0, name = "¡Escribo yo!", price = 35, icon = "📝", desc = "Escribes tú el próximo meme de la ronda." },
	{ key = "Coins500", id = 0, name = "500 monedas", price = 49, icon = "🪙", desc = "500 monedas para la tienda.", coins = 500 },
	{ key = "Coins1500", id = 0, name = "1.500 monedas", price = 119, icon = "💰", desc = "1.500 monedas para la tienda.", coins = 1500 },
	{ key = "Coins5000", id = 0, name = "5.000 monedas", price = 349, icon = "🏦", desc = "5.000 monedas para la tienda.", coins = 5000 },
} :: { Item }

-- Multiplicadores de monedas por pase (se multiplican entre sí)
Monetization.CoinMultipliers = { DoubleCoins = 2, VIP = 1.25 }

function Monetization.Find(list: { Item }, field: "key" | "id", value: any): Item?
	for _, item in ipairs(list) do
		if (item :: any)[field] == value and item.id ~= 0 then
			return item
		end
	end
	return nil
end

return Monetization
