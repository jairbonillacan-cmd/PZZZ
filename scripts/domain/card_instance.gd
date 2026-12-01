class_name CardInstance
extends RefCounted
## Instancia única de una carta física (acabado, desgaste, protección y gradeo multi-certificadora).

var instance_uid: String = ""
var definition_id: String = ""
var set_id: String = ""
var finish: String = "standard"
var condition: CardCondition = null
var protection: String = "raw"
var is_graded: bool = false
var grading_company: String = ""
var psa_grade: int = 0
var grade_score: float = 0.0
var score_1000: int = 0
var is_black_label: bool = false
var is_pristine: bool = false
var is_error_certified: bool = false
var misprint_tag: String = ""
var grade_label: String = ""
var cert_number: String = ""
var subgrade_report: Dictionary = {}


static func create_new(
	uid: String,
	def_id: String,
	p_set_id: String,
	p_finish: String,
	p_condition: CardCondition
) -> CardInstance:
	var inst: CardInstance = CardInstance.new()
	inst.instance_uid = uid
	inst.definition_id = def_id
	inst.set_id = p_set_id
	inst.finish = p_finish
	inst.condition = p_condition
	return inst


func to_dict() -> Dictionary:
	return {
		"instance_uid": instance_uid,
		"definition_id": definition_id,
		"set_id": set_id,
		"finish": finish,
		"condition": condition.to_dict() if condition != null else {},
		"protection": protection,
		"is_graded": is_graded,
		"grading_company": grading_company,
		"psa_grade": psa_grade,
		"grade_score": grade_score,
		"score_1000": score_1000,
		"is_black_label": is_black_label,
		"is_pristine": is_pristine,
		"is_error_certified": is_error_certified,
		"misprint_tag": misprint_tag,
		"grade_label": grade_label,
		"cert_number": cert_number,
		"subgrade_report": subgrade_report.duplicate(true),
	}


static func from_dict(data: Dictionary) -> CardInstance:
	var inst: CardInstance = CardInstance.new()
	inst.instance_uid = str(data.get("instance_uid", ""))
	inst.definition_id = str(data.get("definition_id", ""))
	inst.set_id = str(data.get("set_id", ""))
	inst.finish = str(data.get("finish", "standard"))

	var raw_cond: Variant = data.get("condition", {})
	if raw_cond is Dictionary:
		var cond_dict: Dictionary = raw_cond
		inst.condition = CardCondition.from_dict(cond_dict)
	else:
		inst.condition = CardCondition.new()

	inst.protection = str(data.get("protection", "raw"))
	inst.is_graded = bool(data.get("is_graded", false))
	inst.grading_company = str(data.get("grading_company", "PCA" if inst.is_graded else ""))
	inst.psa_grade = int(data.get("psa_grade", 0))
	inst.grade_score = float(data.get("grade_score", float(inst.psa_grade)))
	inst.score_1000 = int(data.get("score_1000", 0))
	inst.is_black_label = bool(data.get("is_black_label", false))
	inst.is_pristine = bool(data.get("is_pristine", false))
	inst.is_error_certified = bool(data.get("is_error_certified", false))
	inst.misprint_tag = str(data.get("misprint_tag", ""))
	inst.grade_label = str(data.get("grade_label", ""))
	inst.cert_number = str(data.get("cert_number", ""))

	var raw_report: Variant = data.get("subgrade_report", {})
	if raw_report is Dictionary:
		var report_dict: Dictionary = raw_report
		inst.subgrade_report = report_dict.duplicate(true)

	return inst
