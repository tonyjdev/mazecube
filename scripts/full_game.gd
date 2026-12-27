class_name FullGame
extends Node
## Compra del juego completo en Google Play (ver GameState.full_game).
##
## Solo hace algo en la versión de Google Play, la exportada con la
## característica «demo»: en ella se juega gratis hasta Levels.DEMO_LEVELS y el
## resto se desbloquea con una compra única (PRODUCT). Las demás versiones
## tienen todos los niveles.
##
## - La compra va con la cuenta de Google. Al arrancar (y al volver a la
##   aplicación) se pregunta a Google Play si está hecha, así que se recupera
##   sola al reinstalar o cambiar de móvil.
## - Se apunta en el dispositivo (SAVE_PATH) para poder jugar sin conexión. Solo
##   se quita si Google Play contesta que ya no la hay (un reembolso). Va aparte
##   del progreso: borrarlo no quita la compra.
## - Hay que confirmarla a Google (acknowledge) o la devuelve a los tres días.
## - No hay servidor que la compruebe.
## - Con `selling` a false no se vende: la ventana dice «Próximamente», no se
##   conecta con Google Play y tools/export_play.sh no incluye los pagos.

## Ha cambiado algo de lo que se enseña: comprado, precio o mensaje.
signal changed

## La venta está abierta. Lo lee también tools/export_play.sh.
static var selling := false

## Id del producto en Play Console (compra única, no consumible).
const PRODUCT := "full_game"
const SAVE_PATH := "user://full_game.cfg"
## Espera antes de volver a conectar con Google Play, si falla.
const RETRY_TIME := 10.0

## Precio con su moneda, como lo da Google Play (vacío si aún no se sabe).
var price := ""
## Clave del último mensaje para el jugador (vacía si no hay).
var message := ""
## Hay una compra o una restauración en marcha.
var busy := false

var _owned := false
var _client: Node
var _restoring := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.has_feature("demo"):
		return
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		_owned = cfg.get_value("full_game", "owned", false)
	_apply()
	if selling:
		start(BillingClient.new())


## Empieza a usar `client` (un BillingClient).
func start(client: Node) -> void:
	_client = client
	add_child(client)
	client.connected.connect(_on_connected)
	client.disconnected.connect(_retry)
	client.connect_error.connect(_on_connect_error)
	client.query_product_details_response.connect(_on_product_details)
	client.query_purchases_response.connect(_on_purchases)
	client.on_purchase_updated.connect(_on_purchase_updated)
	client.start_connection()


func _notification(what: int) -> void:
	# Un pago pendiente (en efectivo, por ejemplo) puede completarse fuera.
	if what == NOTIFICATION_APPLICATION_RESUMED and _is_ready() and not busy:
		_client.query_purchases(BillingClient.ProductType.INAPP)


func is_owned() -> bool:
	return _owned


## Abre la ventana de pago de Google Play.
func buy() -> void:
	if busy or _owned:
		return
	if not _is_ready() or price.is_empty():
		_reconnect()
		_say("FULL_GAME_UNAVAILABLE")
		return
	busy = true
	_say("")
	var result: Dictionary = _client.purchase(PRODUCT)
	if result.get("response_code", BillingClient.BillingResponseCode.ERROR) != BillingClient.BillingResponseCode.OK:
		busy = false
		_say("FULL_GAME_FAILED")


## Vuelve a preguntar a Google Play si la compra está hecha.
func restore() -> void:
	if busy or _owned:
		return
	if not _is_ready():
		_reconnect()
		_say("FULL_GAME_UNAVAILABLE")
		return
	busy = true
	_restoring = true
	_say("")
	_client.query_purchases(BillingClient.ProductType.INAPP)


func clear_message() -> void:
	message = ""


func _is_ready() -> bool:
	return _client != null and _client.is_ready()


func _on_connected() -> void:
	_client.query_product_details(PackedStringArray([PRODUCT]), BillingClient.ProductType.INAPP)
	_client.query_purchases(BillingClient.ProductType.INAPP)


func _on_connect_error(_code: int, _text: String) -> void:
	_retry()


func _retry() -> void:
	busy = false
	_restoring = false
	changed.emit()
	await get_tree().create_timer(RETRY_TIME).timeout
	_reconnect()


func _reconnect() -> void:
	if _client == null:
		return
	if _client.get_connection_state() == BillingClient.ConnectionState.DISCONNECTED:
		_client.start_connection()
	elif _is_ready() and price.is_empty():
		_on_connected()


func _on_product_details(response: Dictionary) -> void:
	if response["response_code"] != BillingClient.BillingResponseCode.OK:
		return
	for product: Dictionary in response.get("product_details", []):
		var offers: Variant = product.get("one_time_purchase_offer_details_list")
		if product["product_id"] == PRODUCT and offers:
			price = offers[0]["formatted_price"]
	changed.emit()


## Compras que tiene la cuenta. Si contesta bien y no está, no la hay.
func _on_purchases(response: Dictionary) -> void:
	var asked := _restoring
	_restoring = false
	if asked:
		busy = false
	if response["response_code"] != BillingClient.BillingResponseCode.OK:
		_say("FULL_GAME_UNAVAILABLE" if asked else message)
		return
	var state := _read_purchases(response.get("purchases", []))
	_set_owned(state == BillingClient.PurchaseState.PURCHASED)
	if state == BillingClient.PurchaseState.PENDING:
		_say("FULL_GAME_PENDING")
	elif asked:
		_say("FULL_GAME_RESTORED" if _owned else "FULL_GAME_NOT_FOUND")


## Resultado de la ventana de pago.
func _on_purchase_updated(response: Dictionary) -> void:
	busy = false
	match response["response_code"]:
		BillingClient.BillingResponseCode.OK:
			match _read_purchases(response.get("purchases", [])):
				BillingClient.PurchaseState.PURCHASED:
					_set_owned(true)
					_say("FULL_GAME_THANKS")
				BillingClient.PurchaseState.PENDING:
					_say("FULL_GAME_PENDING")
				_:
					_say("")
		BillingClient.BillingResponseCode.USER_CANCELED:
			_say("")
		BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED:
			restore()
		_:
			_say("FULL_GAME_FAILED")


## Estado de la compra del juego completo entre `purchases`; si está pagada y
## sin confirmar, la confirma.
func _read_purchases(purchases: Array) -> int:
	var state := BillingClient.PurchaseState.UNSPECIFIED_STATE
	for purchase: Dictionary in purchases:
		if not PRODUCT in purchase["product_ids"]:
			continue
		if purchase["purchase_state"] == BillingClient.PurchaseState.PURCHASED:
			if not purchase["is_acknowledged"]:
				_client.acknowledge_purchase(purchase["purchase_token"])
			return BillingClient.PurchaseState.PURCHASED
		state = purchase["purchase_state"]
	return state


func _set_owned(value: bool) -> void:
	if value == _owned:
		return
	_owned = value
	var cfg := ConfigFile.new()
	cfg.set_value("full_game", "owned", _owned)
	cfg.save(SAVE_PATH)
	_apply()
	changed.emit()


func _apply() -> void:
	Levels.demo = not _owned


func _say(key: String) -> void:
	message = key
	changed.emit()
