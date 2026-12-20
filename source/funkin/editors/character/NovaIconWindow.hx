package funkin.editors.character;

import flixel.FlxBasic;
import haxe.Json;

/**
 * "Icon Info" de Nova: id del icono, escala, offsets, Flip X, Pixel y el icono completo (normal y perdiendo).
 * Los valores se guardan en character.extra y se escriben en el healthIcon al guardar como V-Slice JSON.
 */
class NovaIconWindow {
	public var items:Array<FlxBasic> = [];
	public var width:Int = 340;
	public var height:Int = 300;
	public var x:Float = 0;
	public var y:Float = 0;

	var ed:CharacterEditor;
	var header:NovaButton;
	var headerText:UIText;
	var body:NovaButton;
	var idBox:UITextBox;
	var scaleStep:UINumericStepper;
	var offX:UINumericStepper;
	var offY:UINumericStepper;
	var flipChk:UICheckbox;
	var pixelChk:UICheckbox;
	var prevA:FlxSprite;
	var prevB:FlxSprite;
	var texts:Array<{t:UIText, ui:UISprite}> = [];

	var prevTop:Float = 0;
	var iconScale:Float = 1;
	var flip:Bool = false;
	var pixel:Bool = false;
	var ox:Float = 0;
	var oy:Float = 0;

	public function new(ed:CharacterEditor) {
		this.ed = ed;
		loadFromJson();

		header = new NovaButton("window_header_blue", width, 22, null);
		body = new NovaButton("window_body", width, height - 22, null);
		headerText = new UIText(0, 0, 0, "Icon Info", 14);
		items.push(body); items.push(header); items.push(headerText);

		idBox = new UITextBox(0, 0, ed.character.icon != null ? ed.character.icon : ed.character.curCharacter, width - 24, 26, false, true);
		idBox.onChange = (t:String) -> {
			ed.character.icon = t;
			refresh();
		};
		add(idBox, "Asset Path");

		scaleStep = new UINumericStepper(0, 0, iconScale, 0.1, 2, 0.1, 10, 104, 26, true);
		scaleStep.onChange = (t:String) -> {
			@:privateAccess scaleStep.__onChange(t);
			iconScale = scaleStep.value;
			apply();
		};
		add(scaleStep, "Scale");

		offX = new UINumericStepper(0, 0, ox, 1, 2, null, null, 104, 26, true);
		offX.onChange = (t:String) -> {
			@:privateAccess offX.__onChange(t);
			ox = offX.value;
			apply();
		};
		add(offX, "Offset X");

		offY = new UINumericStepper(0, 0, oy, 1, 2, null, null, 104, 26, true);
		offY.onChange = (t:String) -> {
			@:privateAccess offY.__onChange(t);
			oy = offY.value;
			apply();
		};
		add(offY, "Offset Y");

		flipChk = new UICheckbox(0, 0, "Flip X", flip, 0, true);
		flipChk.onChecked = (v:Bool) -> { flip = v; apply(); };
		items.push(flipChk);

		pixelChk = new UICheckbox(0, 0, "Pixel", pixel, 0, true);
		pixelChk.onChecked = (v:Bool) -> { pixel = v; apply(); };
		items.push(pixelChk);

		prevA = new FlxSprite();
		prevB = new FlxSprite();
		items.push(prevA); items.push(prevB);
		refresh();
	}

	function add(ui:UISprite, label:String) {
		var t = new UIText(0, 0, 0, label, 12);
		items.push(ui); items.push(t);
		texts.push({t: t, ui: ui});
	}

	function loadFromJson() {
		// si el personaje viene de un JSON de V-Slice, se leen sus ajustes de icono
		try {
			if (ed.saveFormat == CharFormats.VSLICE && ed.charSrc != null && sys.FileSystem.exists(ed.charSrc)) {
				var d:Dynamic = Json.parse(sys.io.File.getContent(ed.charSrc));
				var h:Dynamic = d.healthIcon;
				if (h != null) {
					if (h.scale != null) iconScale = h.scale;
					if (h.flipX != null) flip = h.flipX;
					if (h.isPixel != null) pixel = h.isPixel;
					if (h.offsets is Array) { ox = (h.offsets : Array<Float>)[0]; oy = (h.offsets : Array<Float>)[1]; }
				}
			}
		} catch (e) {}
		store();
	}

	function store() {
		CharFormats.iconInfo = {scale: iconScale, flipX: flip, isPixel: pixel, offsets: [ox, oy]};
	}

	public function place(nx:Float, ny:Float) {
		x = nx; y = ny;
		header.setPosition(x, y);
		headerText.setPosition(x + 10, y + 2);
		body.setPosition(x, y + 22);
		var py = y + 22 + 20;
		put(idBox, x + 12, py);
		py += 46;
		put(scaleStep, x + 12, py);
		put(offX, x + 12 + 114, py);
		put(offY, x + 12 + 228, py);
		py += 38;
		flipChk.setPosition(x + 12, py);
		pixelChk.setPosition(x + 112, py);
		prevTop = py + 34;
		apply();
	}

	function put(ui:UISprite, px:Float, py:Float) {
		ui.setPosition(px, py);
		for (e in texts) if (e.ui == ui) e.t.setPosition(px, py - 14);
	}

	function refresh() {
		for (s in [prevA, prevB]) s.visible = false;
		try {
			var id = idBox.label.text;
			var path = Paths.image('icons/$id');
			if (!Assets.exists(path)) path = Paths.image('icons/icon-$id');
			if (!Assets.exists(path)) return;
			var bmp = Assets.getBitmapData(path);
			var sz = Std.int(bmp.height);
			var fw = bmp.width >= sz * 2 ? sz : bmp.width;
			var frames = Std.int(bmp.width / fw);
			prevA.loadGraphic(path, true, fw, sz);
			prevB.loadGraphic(path, true, fw, sz);
			prevA.animation.add("i", [0]); prevA.animation.play("i");
			prevB.animation.add("i", [frames > 1 ? 1 : 0]); prevB.animation.play("i");
			prevA.visible = prevB.visible = true;
			apply();
		} catch (e) {}
	}

	function apply() {
		store();
		for (s in [prevA, prevB]) {
			if (s.graphic == null) continue;
			var base:Float = 100;
			var k = base / Math.max(1, Math.max(s.frameWidth, s.frameHeight)) * Math.min(iconScale, 1.5);
			s.scale.set(k, k);
			s.updateHitbox();
			s.flipX = flip;
			s.antialiasing = !pixel;
		}
		// cada icono se centra en su cuadro de 100x100 y se desplaza por los offsets
		var cy = prevTop + 50;
		for (e in [{s: prevA, cx: x + 90}, {s: prevB, cx: x + 250}]) {
			if (e.s.graphic == null) continue;
			e.s.x = e.cx - e.s.width / 2 + ox * 0.3;
			e.s.y = cy - e.s.height / 2 + oy * 0.3;
		}
	}
}
