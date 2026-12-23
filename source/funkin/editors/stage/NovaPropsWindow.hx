package funkin.editors.stage;

import funkin.editors.character.NovaButton;
import funkin.editors.stage.elements.*;

/**
 * "Props": lista de props y personajes del stage (estilo Nova) con el diseno de ventanas
 * de CE-SLICE. Usa los botones de StageSpritesWindow como datos (seleccionar, ocultar, editar, borrar).
 */
class NovaPropsWindow {
	public var items:Array<FlxSprite> = [];
	public var width:Int = 400;
	public var height:Int = 400;
	public var x:Float = 0;
	public var y:Float = 0;

	static inline var ROW:Int = 40;
	static inline var FOOT:Int = 56;

	var ed:StageEditor;
	var header:NovaButton;
	var headerText:UIText;
	var body:UISliceSprite;
	var listCam:FlxCamera;
	var rows:Array<FlxSprite> = [];
	var rowInfo:Array<{b:StageElementButton, btn:UIButton, chk:UICheckbox}> = [];
	var sig:String = "";
	var scroll:Float = 0;
	var contentH:Float = 0;
	var dragging:Bool = false;
	var moved:Float = 0;
	var sel:StageElementButton = null;

	var addBtn:UIButton; var delBtn:UIButton; var editBtn:UIButton;
	var addSp:FlxSprite; var delSp:FlxSprite; var editSp:FlxSprite;
	var selText:UIText;

	public function new(ed:StageEditor) {
		this.ed = ed;
		header = new NovaButton("window_header_blue", width, 22, null);
		body = new UISliceSprite(0, 0, width, height - 22, "editors/ui/inputbox");
		headerText = new UIText(0, 0, 0, "Props", 14);
		items.push(body); items.push(header); items.push(headerText);

		addBtn = fb("anadir", () -> { var w = ed.stageSpritesWindow; if (w != null && w.addButton != null) w.addButton.callback(); });
		delBtn = fb("borrar", () -> { if (sel != null) { var b = sel; sel = null; b.onDelete(); } });
		editBtn = fb("editors/character/ic_lapiz", () -> { if (sel != null) sel.onEdit(); });
		addSp = iconOf.get(addBtn); delSp = iconOf.get(delBtn); editSp = iconOf.get(editBtn);
		selText = new UIText(0, 0, 0, "", 12);
		items.push(selText);

		listCam = new FlxCamera(0, 0, width - 8, height - 22 - FOOT - 8);
		listCam.bgColor = 0;
		FlxG.cameras.add(listCam, false);
	}

	var iconOf:Map<UIButton, FlxSprite> = [];
	function fb(ic:String, cb:Void->Void):UIButton {
		var b = new UIButton(0, 0, null, cb, 64, 40);
		var s = new FlxSprite().loadGraphic(Paths.image(ic.indexOf("/") >= 0 ? ic : "gamebanana/ic_" + ic));
		s.setGraphicSize(26, 26);
		s.updateHitbox();
		items.push(b); items.push(s);
		iconOf.set(b, s);
		return b;
	}

	public function destroy() {
		if (listCam != null) { FlxG.cameras.remove(listCam, true); listCam = null; }
	}

	public function place(nx:Float, ny:Float, h:Int) {
		x = nx; y = ny; height = h;
		body.bHeight = height - 22;
		header.setPosition(x, y);
		headerText.setPosition(x + 10, y + 2);
		body.setPosition(x, y + 22);
		listCam.x = x + 4; listCam.y = y + 22 + 4;
		listCam.width = width - 8; listCam.height = height - 22 - FOOT - 8;
		listCam.setSize(Std.int(width - 8), Std.int(height - 22 - FOOT - 8));
		var fy = y + height - FOOT + 8;
		putB(addBtn, x + 10, fy);
		putB(delBtn, x + 10 + 72, fy);
		putB(editBtn, x + 10 + 144, fy);
		selText.setPosition(x + 10 + 220, fy + 12);
	}

	function putB(b:UIButton, px:Float, py:Float) {
		b.setPosition(px, py);
		var s = iconOf.get(b);
		s.setPosition(px + (b.bWidth - s.width) / 2, py + (b.bHeight - s.height) / 2);
	}

	function signature(list:Array<StageElementButton>):String {
		var s = "";
		for (b in list) s += b.getName() + "|";
		return s;
	}

	function rebuild(list:Array<StageElementButton>) {
		for (r in rows) { ed.uiGroup.remove(r, true); r.destroy(); }
		rows = []; rowInfo = [];
		var cy:Float = 0;
		function section(t:String) {
			var l = new UIText(8, cy + 8, 0, t, 14);
			l.cameras = [listCam];
			rows.push(l);
			cy += 30;
		}
		function row(b:StageElementButton) {
			var btn = new UIButton(4, cy, b.getName(), () -> { if (moved < 8) { sel = b; b.onSelect(); } }, width - 8 - 56, ROW - 4);
			btn.field.alignment = LEFT;
			btn.cameras = [listCam];
			var chk = new UICheckbox(width - 8 - 44, cy + 8, "", !b.isHidden, 0, true);
			chk.onChecked = (v:Bool) -> { b.isHidden = !v; b.updateInfo(); };
			chk.cameras = [listCam];
			rows.push(btn); rows.push(chk);
			rowInfo.push({b: b, btn: btn, chk: chk});
			cy += ROW;
		}
		section("Props:");
		for (b in list) if (!(b is StageCharacterButton)) row(b);
		section("Characters:");
		for (b in list) if (b is StageCharacterButton) row(b);
		contentH = cy + 8;
		for (r in rows) ed.uiGroup.add(r);
		var max = Math.max(0, contentH - listCam.height);
		if (scroll > max) scroll = max;
	}

	public function update(elapsed:Float) {
		var w = ed.stageSpritesWindow;
		if (w == null) return;
		var list:Array<StageElementButton> = [for (b in w.buttons.members) if (b != null && b.exists) b];
		var s = signature(list);
		if (s != sig) { sig = s; rebuild(list); }

		// seleccion y checkboxes
		for (r in rowInfo) {
			var on = r.b.selected;
			r.btn.color = on ? 0xFF6FA8FF : 0xFFFFFFFF;
			r.btn.field.color = on ? 0xFF6FA8FF : 0xFFFFFFFF;
			r.chk.checked = !r.b.isHidden;
			if (r.b.selected) sel = r.b;
		}
		if (sel != null && !list.contains(sel)) sel = null;
		selText.text = sel == null ? "" : sel.getName();
		editSp.alpha = delSp.alpha = sel == null ? 0.4 : 1;

		// scroll con el dedo / rueda dentro de la lista
		FlxG.mouse.getScreenPosition(ed.uiCamera, _p);
		var inList = _p.x >= listCam.x && _p.x <= listCam.x + listCam.width && _p.y >= listCam.y && _p.y <= listCam.y + listCam.height;
		var max = Math.max(0, contentH - listCam.height);
		if (inList && FlxG.mouse.wheel != 0) scroll -= FlxG.mouse.wheel * ROW;
		if (FlxG.mouse.justPressed && inList) { dragging = true; moved = 0; }
		if (dragging) {
			if (FlxG.mouse.pressed) {
				scroll -= FlxG.mouse.deltaScreenY;
				moved += Math.abs(FlxG.mouse.deltaScreenY);
			} else dragging = false;
		}
		scroll = Math.max(0, Math.min(max, scroll));
		listCam.scroll.y = scroll;
		for (r in rowInfo) { var ok = inList; r.btn.shouldPress = ok; }
	}
	var _p:FlxPoint = FlxPoint.get();
}
