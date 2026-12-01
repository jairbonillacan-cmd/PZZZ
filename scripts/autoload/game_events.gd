extends Node
## Bus global de eventos desacoplado entre el mundo 3D, los servicios y la interfaz HUD.

signal interaction_prompt_changed(prompt_text: String, is_visible: bool)
signal station_mode_changed(is_in_station: bool, sub_view_name: String)
signal lamp_mode_changed(mode_name: String, energy: float)
signal card_summary_changed(summary_text: String)
signal inspection_state_changed(is_inspecting: bool, protection: String, guide_enabled: bool, is_from_shelf: bool)
signal grading_report_ready(report: Dictionary)
signal grading_report_closed()
signal shelf_placement_changed(placed_on_shelf: bool)
signal camera_shake_requested(intensity: float, duration: float)
signal settings_changed()
signal settings_modal_toggled(is_open: bool)
signal grader_selection_changed(company_code: String, fee_usd: float, tagline: String)
