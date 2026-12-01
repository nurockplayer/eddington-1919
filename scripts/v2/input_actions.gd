extends RefCounted
## V2 action names. Default bindings live in project.godot.
## Menus use Godot's ui_accept, ui_cancel and focus/navigation actions.

const PAUSE := &"pause"
const OPEN_LOG := &"open_log"
const CANCEL := &"ui_cancel"
const DIALOGUE_ADVANCE := &"dlg_advance"
const DIALOGUE_CHOICES := [
	&"dlg_choice_1", &"dlg_choice_2", &"dlg_choice_3", &"dlg_choice_4", &"dlg_choice_5",
	&"dlg_choice_6", &"dlg_choice_7", &"dlg_choice_8", &"dlg_choice_9",
]
const VOYAGE_CONTINUE := &"voyage_continue"

const LB_PAN := [&"lb_left", &"lb_right", &"lb_up", &"lb_down"]
const LB_ARROWS := [&"lb_arrow_left", &"lb_arrow_right", &"lb_arrow_up", &"lb_arrow_down"]
const LB_LOUPE_MOVE := [&"lb_loupe_left", &"lb_loupe_right", &"lb_loupe_up", &"lb_loupe_down"]
const LB_FINE := &"lb_fine"
const LB_ROT_CCW := &"lb_rot_ccw"
const LB_ROT_CW := &"lb_rot_cw"
const LB_FLIP := &"lb_flip"
const LB_LOUPE := &"lb_loupe"
const LB_RESET := &"lb_reset"
const LB_CONFIRM := &"lb_confirm"
const ST_TRIM_SLOWER := &"st_trim_slower"
const ST_TRIM_FASTER := &"st_trim_faster"
const ST_FINE := &"st_fine"
const ST_BEGIN := &"st_begin"
const ST_SHUTTER := &"st_shutter"
const ST_HOLDER := &"st_holder"
const DR_AGITATE := &"dr_agitate"
const DR_DIAL_LEFT := &"dr_dial_left"
const DR_DIAL_RIGHT := &"dr_dial_right"
const DR_BLINK := &"dr_blink"
const DR_ZOOM := &"dr_zoom"
