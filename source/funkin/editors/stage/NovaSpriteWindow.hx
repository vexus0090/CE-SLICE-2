package funkin.editors.stage;

import funkin.editors.character.NovaButton;

/** "Sprite Info": posicion, escala y angulo del sprite seleccionado, con el mismo diseno que Character Data. */
class NovaSpriteWindow {
	public var items:Array<FlxSprite> = [];
	public var width:Int = 340;
	public var height:Int = 232;
	public var x:Float = 0;
	public var y:Float = 0;

	var ed:StageEditor;
	var cur:FunkinSprite = null;
	var header:NovaButton;
	var headerText:UIText;
	var body:UISliceSprite;
	var nameText:UIText;
	var xs:UINumericStepper;
	var ys:UINumericStepper;
	var sxs:UINumericStepper;
	var scy:UINumericStepper;
	var angs:UINumericStepper;
	var labels:Array<{t:UIText, ui:UISprite}> = [];

	public function new(ed:StageEditor) {
		this.ed = ed;
		header = new NovaButton("window_header_blue", width, 22, null);
		body = new UISliceSprite(0, 0, width, height - 22, "editors/ui/normal-popup");
		headerText = new UIText(0, 0, 0, "Sprite Info", 14);
		nameText = new UIText(0, 0, 0, "(nada seleccionado)", 14);
		items.push(body); items.push(header); items.push(headerText); items.push(nameText);

		xs = stepper("X", 1, (v) -> ed.applyTransform(cur, v, null, null, null, null));
		ys = stepper("Y", 1, (v) -> ed.applyTransform(cur, null, v, null, null, null));
		sxs = stepper("Scale X", 0.05, (v) -> ed.applyTransform(cur, null, null, v, null, null));
		scy = stepper("Scale Y", 0.05, (v) -> ed.applyTransform(cur, null, null, null, v, null));
		angs = stepper("Angle", 1, (v) -> ed.applyTransform(cur, null, null, null, null, v));
	}

	function stepper(label:String, step:Float, cb:Float->Void):UINumericStepper {
		var s = new UINumericStepper(0, 0, 0, step, 2, null, null, 150, 26, true);
		s.onChange = (t:String) -> {
			@:privateAccess s.__onChange(t);
			if (cur != null) cb(s.value);
		};
		var l = new UIText(0, 0, 0, label, 12);
		items.push(s); items.push(l);
		labels.push({t: l, ui: s});
		return s;
	}

	public function place(nx:Float, ny:Float) {
		x = nx; y = ny;
		header.setPosition(x, y);
		headerText.setPosition(x + 10, y + 2);
		body.setPosition(x, y + 22);
		nameText.setPosition(x + 12, y + 22 + 8);
		var py = y + 22 + 52;
		put(xs, x + 12, py); put(ys, x + 12 + 164, py);
		py += 46;
		put(sxs, x + 12, py); put(scy, x + 12 + 164, py);
		py += 46;
		put(angs, x + 12, py);
	}

	function put(ui:UISprite, px:Float, py:Float) {
		ui.setPosition(px, py);
		for (e in labels) if (e.ui == ui) e.t.setPosition(px, py - 14);
	}

	inline function editing(s:UINumericStepper):Bool {
		var f = false;
		try f = s.field.focused catch (e) {}
		return f;
	}

	function fill(force:Bool) {
		if (cur == null) {
			nameText.text = "(nada seleccionado)";
			return;
		}
		nameText.text = cur.name != null ? cur.name : "sprite";
		if (force || !editing(xs)) xs.value = cur.x;
		if (force || !editing(ys)) ys.value = cur.y;
		if (force || !editing(sxs)) sxs.value = cur.scale.x;
		if (force || !editing(scy)) scy.value = cur.scale.y;
		if (force || !editing(angs)) angs.value = cur.angle;
	}

	public function update() {
		var sel:FunkinSprite = null;
		for (s in ed.selection) if (s is FunkinSprite) { sel = cast s; break; }
		if (sel != cur) {
			cur = sel;
			fill(true);
		} else if (cur != null && (xs.value != cur.x || ys.value != cur.y || sxs.value != cur.scale.x || scy.value != cur.scale.y || angs.value != cur.angle))
			fill(false);
	}
}
