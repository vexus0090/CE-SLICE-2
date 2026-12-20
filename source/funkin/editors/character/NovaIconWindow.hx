package funkin.editors.character;

/**
 * "Icon Info": solo el nombre (id) del icono y el icono completo (cuadro normal y perdiendo).
 */
class NovaIconWindow {
	public var items:Array<FlxSprite> = [];
	public var width:Int = 340;
	public var height:Int = 210;
	public var x:Float = 0;
	public var y:Float = 0;

	var ed:CharacterEditor;
	var header:NovaButton;
	var headerText:UIText;
	var body:UISliceSprite;
	var idBox:UITextBox;
	var idLabel:UIText;
	var prevA:FlxSprite;
	var prevB:FlxSprite;
	var prevTop:Float = 0;

	public function new(ed:CharacterEditor) {
		this.ed = ed;

		header = new NovaButton("window_header_blue", width, 22, null);
		body = new UISliceSprite(0, 0, width, height - 22, "editors/ui/normal-popup");
		headerText = new UIText(0, 0, 0, "Icon Info", 14);
		items.push(body); items.push(header); items.push(headerText);

		idBox = new UITextBox(0, 0, ed.character.icon != null ? ed.character.icon : ed.character.curCharacter, width - 24, 26, false, true);
		idBox.onChange = (t:String) -> {
			ed.character.icon = t;
			refresh();
		};
		idLabel = new UIText(0, 0, 0, "Asset Path", 12);
		items.push(idBox); items.push(idLabel);

		prevA = new FlxSprite();
		prevB = new FlxSprite();
		items.push(prevA); items.push(prevB);
		refresh();
	}

	public function place(nx:Float, ny:Float) {
		x = nx; y = ny;
		header.setPosition(x, y);
		headerText.setPosition(x + 10, y + 2);
		body.setPosition(x, y + 22);
		idBox.setPosition(x + 12, y + 22 + 22);
		idLabel.setPosition(x + 12, y + 22 + 8);
		prevTop = y + 22 + 22 + 26 + 12;
		layoutIcons();
	}

	function refresh() {
		prevA.visible = prevB.visible = false;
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
			layoutIcons();
		} catch (e) {}
	}

	function layoutIcons() {
		for (e in [{s: prevA, cx: x + width * 0.27}, {s: prevB, cx: x + width * 0.73}]) {
			if (e.s.graphic == null) continue;
			var k = 100 / Math.max(1, Math.max(e.s.frameWidth, e.s.frameHeight));
			e.s.scale.set(k, k);
			e.s.updateHitbox();
			e.s.x = e.cx - e.s.width / 2;
			e.s.y = prevTop + 50 - e.s.height / 2;
		}
	}
}
