package funkin.editors.stage;

import funkin.editors.character.NovaButton;

/** Panel tactil con los botones de Nova para el editor de stages. */
class StageMobilePanel {
	public var buttons:Array<NovaButton> = [];
	var ed:StageEditor;
	var items:Array<{b:NovaButton, x:Float, y:Float}> = [];
	var step:Float = 1;
	var centerBtn:NovaButton;

	public function new(ed:StageEditor) {
		this.ed = ed;

		put("btn_cam", 0, 0, 64, 64, () -> ed.resetZoom());
		put("btn_dash", 72, 7, 50, 50, () -> ed.zoomBy(-0.25));
		put("btn_plus", 130, 0, 64, 64, () -> ed.zoomBy(0.25));
		put("btn_s", 202, 0, 64, 64, () -> ed.mobileSave());
		put("btn_h", 274, 0, 64, 64, () -> ed.toggleChars());

		put("btn_1", 0, 72, 60, 58, () -> ed.focusView("boyfriend"));
		put("btn_2", 66, 72, 60, 58, () -> ed.focusView("dad"));
		put("btn_3", 132, 72, 60, 58, () -> ed.focusView("girlfriend"));
		put("btn_prev", 198, 72, 60, 58, () -> ed.undoMobile());
		put("btn_next", 264, 72, 60, 58, () -> ed.redoMobile());

		put("dpad_up", 82, 142, 82, 64, () -> ed.nudge(0, -step));
		put("dpad_left", 0, 212, 82, 64, () -> ed.nudge(-step, 0));
		centerBtn = put("dpad_center", 86, 212, 82, 64, toggleStep);
		put("dpad_right", 172, 212, 82, 64, () -> ed.nudge(step, 0));
		put("dpad_down", 82, 282, 82, 64, () -> ed.nudge(0, step));
		put("btn_esc", 270, 212, 64, 64, () -> ed.exitMobile());
		place();
	}

	function put(frame:String, x:Float, y:Float, w:Int, h:Int, cb:Void->Void):NovaButton {
		var b = new NovaButton(frame, w, h, cb);
		b.uiCam = ed.uiCamera;
		buttons.push(b);
		items.push({b: b, x: x, y: y});
		return b;
	}

	function toggleStep() {
		step = step == 1 ? 10 : 1;
		centerBtn.setFrame(step == 1 ? "dpad_center" : "dpad_center_dark");
	}

	public function place() {
		var x0:Float = ed.uiSwapped ? FlxG.width - 350 : 14;
		var y0:Float = FlxG.height - 65 - 352;
		for (i in items) i.b.setPosition(x0 + i.x, y0 + i.y);
	}
}
