package funkin.editors.character;

/**
 * Panel tactil con la apariencia de Nova (botones del atlas): CAM, zoom, guardar, cantar, flechas de offset.
 */
class CharacterMobilePanel {
	public var buttons:Array<NovaButton> = [];
	var ed:CharacterEditor;
	var items:Array<{b:NovaButton, x:Float, y:Float}> = [];
	var step:Float = 1;
	var camMode:Bool = true;
	var centerBtn:NovaButton;
	var camBtn:NovaButton;

	public function new(ed:CharacterEditor) {
		this.ed = ed;

		camBtn = put("btn_cam", 0, 0, 64, 64, toggleCam);
		put("btn_dash", 72, 7, 50, 50, () -> ed.zoomBy(-0.25));
		put("btn_plus", 130, 0, 64, 64, () -> ed.zoomBy(0.25));
		put("btn_s", 202, 0, 64, 64, () -> ed.mobileSave());

		put("note_L", 0, 72, 60, 58, () -> ed.singAnim("singLEFT"));
		put("note_D", 66, 72, 60, 58, () -> ed.singAnim("singDOWN"));
		put("note_U", 132, 72, 60, 58, () -> ed.singAnim("singUP"));
		put("note_R", 198, 72, 60, 58, () -> ed.singAnim("singRIGHT"));
		put("btn_h", 270, 72, 64, 64, () -> ed.singAnim("idle"));

		put("dpad_up", 82, 142, 82, 64, () -> ed.nudge(0, -step));
		put("dpad_left", 0, 212, 82, 64, () -> ed.nudge(-step, 0));
		centerBtn = put("dpad_center", 86, 212, 82, 64, toggleStep);
		put("dpad_right", 172, 212, 82, 64, () -> ed.nudge(step, 0));
		put("dpad_down", 82, 282, 82, 64, () -> ed.nudge(0, step));
		put("btn_prev", 270, 212, 64, 64, () -> ed.swapUISide());
		place();
	}

	function put(frame:String, x:Float, y:Float, w:Int, h:Int, cb:Void->Void):NovaButton {
		var b = new NovaButton(frame, w, h, cb);
		b.uiCam = ed.uiCamera;
		buttons.push(b);
		items.push({b: b, x: x, y: y});
		return b;
	}

	function toggleCam() {
		camMode = !camMode;
		camBtn.setFrame(camMode ? "btn_cam" : "btn_cam_small");
		ed.changeOffsetDragType(camMode ? funkin.options.Options.CharacterDragMode.NONE : funkin.options.Options.CharacterDragMode.OFFSET);
	}

	function toggleStep() {
		step = step == 1 ? 5 : 1;
		centerBtn.setFrame(step == 1 ? "dpad_center" : "dpad_center_dark");
	}

	public function place() {
		var x0:Float = ed.uiSwapped ? FlxG.width - 350 : 14;
		var y0:Float = FlxG.height - 65 - 352;
		for (i in items) i.b.setPosition(x0 + i.x, y0 + i.y);
	}
}
