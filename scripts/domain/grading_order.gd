class_name GradingOrder
extends RefCounted
## Orden logística de gradeo por lote enviada a PCA, VGS, CGA o LGA con plazo de retorno en días.

const STATUS_IN_TRANSIT: String = "in_transit"
const STATUS_READY: String = "ready_for_pickup"
const STATUS_UNBOXED: String = "unboxed"

var order_id: String = ""
var company_code: String = "PCA"
var card_uids: Array[String] = []
var submitted_day: int = 1
var due_day: int = 6
var fee_paid_usd: float = 0.0
var status: String = STATUS_IN_TRANSIT
var transit_incidents: Array[String] = []


static func create(
	p_order_id: String,
	p_company_code: String,
	p_card_uids: Array[String],
	p_submitted_day: int,
	p_due_day: int,
	p_fee_paid_usd: float
) -> GradingOrder:
	var order: GradingOrder = GradingOrder.new()
	order.order_id = p_order_id
	order.company_code = p_company_code.strip_edges().to_upper()
	for uid: String in p_card_uids:
		order.card_uids.append(uid)
	order.submitted_day = maxi(1, p_submitted_day)
	order.due_day = maxi(order.submitted_day, p_due_day)
	order.fee_paid_usd = snappedf(maxf(0.0, p_fee_paid_usd), 0.01)
	order.status = STATUS_IN_TRANSIT
	return order


func days_remaining(current_day: int) -> int:
	return maxi(0, due_day - current_day)


func to_dict() -> Dictionary:
	var uids_copy: Array[String] = []
	for uid: String in card_uids:
		uids_copy.append(uid)
	var inc_copy: Array[String] = []
	for inc: String in transit_incidents:
		inc_copy.append(inc)
	return {
		"order_id": order_id,
		"company_code": company_code,
		"card_uids": uids_copy,
		"submitted_day": submitted_day,
		"due_day": due_day,
		"fee_paid_usd": fee_paid_usd,
		"status": status,
		"transit_incidents": inc_copy,
	}


static func from_dict(data: Dictionary) -> GradingOrder:
	var order: GradingOrder = GradingOrder.new()
	order.order_id = str(data.get("order_id", ""))
	order.company_code = str(data.get("company_code", "PCA")).to_upper()
	order.submitted_day = maxi(1, int(data.get("submitted_day", 1)))
	order.due_day = maxi(order.submitted_day, int(data.get("due_day", order.submitted_day + 3)))
	order.fee_paid_usd = snappedf(float(data.get("fee_paid_usd", 0.0)), 0.01)
	order.status = str(data.get("status", STATUS_IN_TRANSIT))

	var raw_uids: Variant = data.get("card_uids", [])
	if raw_uids is Array:
		var arr_u: Array = raw_uids
		for item: Variant in arr_u:
			order.card_uids.append(str(item))

	var raw_inc: Variant = data.get("transit_incidents", [])
	if raw_inc is Array:
		var arr_i: Array = raw_inc
		for item: Variant in arr_i:
			order.transit_incidents.append(str(item))

	return order
