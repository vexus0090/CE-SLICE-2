package funkin.editors.character;

/**
 * "Icon Info": solo el nombre (id) del icono y el icono debajo.
 */
class NovaIconWindow {
	public var items:Array<FlxSprite> = [];
	public var width:Int = 250;
	public var height:Int = 160;
	public var x:Float = 0;
	public var y:Float = 0;

	var ed:CharacterEditor;
	var header:NovaButton;
	var headerText:UIText;
	var body:UISliceSprite;
	var idBox:UITextBox;
	var prevA:FlxSprite;
	var prevB:FlxSprite;
	var prevTop:Float = 0;

	public function new(ed:CharacterEditor) {
		this.ed = ed;

		header = new NovaButton("window_header_blue", width, 22, null);
		body = new UISliceSprite(0, 0, width, height - 22, "editors/ui/inputbox");
		headerText = new UIText(0, 0, 0, "Icon Info", 14);
		items.push(body); items.push(header); items.push(headerText);

		idBox = new UITextBox(0, 0, ed.character.icon != null ? ed.character.icon : ed.character.curCharacter, width - 24, 26, false, true);
		idBox.onChange = (t:String) -> {
			ed.character.icon = t;
			refresh();
		};
		items.push(idBox);

		prevA = new FlxSprite();
		items.push(prevA);
		prevB = new FlxSprite();
		items.push(prevB);
		refresh();
	}

	public function place(nx:Float, ny:Float) {
		x = nx; y = ny;
		header.setPosition(x, y);
		headerText.setPosition(x + 10, y + 2);
		body.setPosition(x, y + 22);
		idBox.setPosition(x + 12, y + 22 + 10);
		prevTop = y + 22 + 10 + 26 + 8;
		layoutIcons();
	}

	function refresh() {
		prevA.visible = false;
		prevB.visible = false;
		try {
			var id = idBox.label.text;
			var path = Paths.image('icons/$id');
			if (!Assets.exists(path)) path = Paths.image('icons/icon-$id');
			if (!Assets.exists(path)) return;
			var bmp = Assets.getBitmapData(path);
			var sz = Std.int(bmp.height);
			var fw = bmp.width >= sz * 2 ? sz : bmp.width;
			prevA.loadGraphic(path, true, fw, sz);
			prevA.animation.add("i", [0]); prevA.animation.play("i");
			prevA.visible = true;
			if (bmp.width >= sz * 2) {
				prevB.loadGraphic(path, true, fw, sz);
				prevB.animation.add("i", [1]); prevB.animation.play("i");
				prevB.visible = true;
			}
			layoutIcons();
		} catch (e) {}
	}

	function layoutIcons() {
		if (prevA.graphic == null) return;
		var two = prevB.visible;
		var k = 80 / Math.max(1, Math.max(prevA.frameWidth, prevA.frameHeight));
		prevA.scale.set(k, k);
		prevA.updateHitbox();
		var gap = 24;
		var total = two ? prevA.width * 2 + gap : prevA.width;
		prevA.x = x + width / 2 - total / 2;
		prevA.y = prevTop + 42 - prevA.height / 2;
		if (two) {
			prevB.scale.set(k, k);
			prevB.updateHitbox();
			prevB.x = prevA.x + prevA.width + gap;
			prevB.y = prevA.y;
		}
	}
}
