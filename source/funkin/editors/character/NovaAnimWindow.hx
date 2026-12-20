package funkin.editors.character;


/**
 * "Animation Info" al estilo de Nova: un formulario para la animacion seleccionada (nombre, prefijo,
 * indices, offsets, fps, loop) con botones grandes para cambiar de animacion, agregar, borrar y fantasma.
 * Usa los CharacterAnimButton de CharacterAnimsWindow (ocultos) para aplicar los cambios, asi que el
 * undo, la validacion y el guardado siguen siendo los de Codename.
 */
class NovaAnimWindow {
	public var items:Array<FlxSprite> = [];
	public var width:Int = 440;
	public var height:Int = 318;
	public var x:Float = 0;
	public var y:Float = 0;

	var ed:CharacterEditor;
	var win:CharacterAnimsWindow;
	var cur:String = null;
	var lastFake:String = null;

	var header:NovaButton;
	var headerText:UIText;
	var body:UISliceSprite;
	var nameLabel:UIText;
	var prevBtn:NovaButton;
	var nextBtn:NovaButton;
	var addBtn:NovaButton;
	var delBtn:NovaButton;
	var ghostBtn:UIButton;

	var nameBox:UITextBox;
	var prefixBox:UIAutoCompleteTextBox;
	var indicesBox:UITextBox;
	var offX:UINumericStepper;
	var offY:UINumericStepper;
	var fpsStep:UINumericStepper;
	var loopBox:UICheckbox;
	var labels:Array<{t:UIText, dx:Float, dy:Float}> = [];

	public function new(ed:CharacterEditor, win:CharacterAnimsWindow, ?w:Int) {
		if (w != null) width = w;
		this.ed = ed;
		this.win = win;

		header = new NovaButton("window_header_blue", width, 22, null);
		body = new UISliceSprite(0, 0, width, height - 22, "editors/ui/normal-popup");
		headerText = new UIText(0, 0, 0, "Animation Info", 14);
		add(body); add(header); add(headerText);

		prevBtn = btn("btn_prev", 44, 40, () -> step(-1));
		nextBtn = btn("btn_next", 44, 40, () -> step(1));
		nameLabel = new UIText(0, 0, 0, "", 16);
		add(nameLabel);

		addBtn = btn("btn_plus", 96, 34, () -> addAnim());
		delBtn = btn("btn_minus", 96, 34, () -> delAnim());
		ghostBtn = new UIButton(0, 0, "Ghost", () -> {
			var b = curBtn();
			if (b != null) b.toggleGhost();
		}, 96, 34);
		add(ghostBtn);

		nameBox = new UITextBox(0, 0, "", width - 24, 26, false, true);
		nameBox.onChange = (t:String) -> {
			var b = curBtn();
			if (b == null) return;
			b.changeName(t);
			cur = b.anim;
			ed.playAnimation(cur);
			lastFake = ed.characterFakeAnim;
		};
		add(nameBox);
		label("Name", nameBox);

		prefixBox = new UIAutoCompleteTextBox(0, 0, "", width - 24, 26, false, true);
		prefixBox.suggestItems = CoolUtil.getAnimsListFromSprite(ed.character);
		prefixBox.onChange = (t:String) -> {
			var b = curBtn();
			if (b != null) b.changeAnim(t);
		};
		add(prefixBox);
		label("Prefix", prefixBox);

		indicesBox = new UITextBox(0, 0, "", width - 24, 26, false, true);
		indicesBox.onChange = (t:String) -> {
			var b = curBtn();
			if (b != null) b.changeIndicies(CoolUtil.parseNumberRange(t));
		};
		add(indicesBox);
		label("Indices", indicesBox);

		offX = new UINumericStepper(0, 0, 0, 1, 2, null, null, 104, 26, true);
		offX.onChange = (t:String) -> {
			@:privateAccess offX.__onChange(t);
			var b = curBtn();
			if (b != null) b.changeOffset(offX.value, null);
		};
		add(offX);
		label("Offset X", offX);

		offY = new UINumericStepper(0, 0, 0, 1, 2, null, null, 104, 26, true);
		offY.onChange = (t:String) -> {
			@:privateAccess offY.__onChange(t);
			var b = curBtn();
			if (b != null) b.changeOffset(null, offY.value);
		};
		add(offY);
		label("Offset Y", offY);

		fpsStep = new UINumericStepper(0, 0, 24, 1, 2, 1, 100, 84, 26, true);
		fpsStep.onChange = (t:String) -> {
			@:privateAccess fpsStep.__onChange(t);
			var b = curBtn();
			if (b != null) b.changeFPS(fpsStep.value);
		};
		add(fpsStep);
		label("Frame Rate", fpsStep);

		loopBox = new UICheckbox(0, 0, "Looped", false, 0, true);
		loopBox.onChecked = (v:Bool) -> {
			var b = curBtn();
			if (b != null) b.changeLooping(v);
		};
		add(loopBox);
	}

	function add(i:FlxSprite) items.push(i);

	function btn(frame:String, w:Int, h:Int, cb:Void->Void):NovaButton {
		var b = new NovaButton(frame, w, h, cb);
		b.uiCam = ed.uiCamera;
		add(b);
		return b;
	}

	function label(t:String, ui:UISprite) {
		var l = new UIText(0, 0, 0, t, 12);
		add(l);
		labels.push({t: l, dx: 0, dy: 0});
		labelOf.set(ui, l);
	}

	var labelOf:Map<UISprite, UIText> = [];

	inline function curBtn():CharacterAnimButton
		return cur == null ? null : win.animButtons.get(cur);

	function step(d:Int) {
		var list = win.animsList;
		if (list.length == 0) return;
		var i = list.indexOf(cur) + d;
		if (i < 0) i = list.length - 1;
		if (i >= list.length) i = 0;
		var b = win.animButtons.get(list[i]);
		if (b != null && b.valid) ed.playAnimation(list[i]);
		else select(list[i]);
	}

	function addAnim() {
		win.generateAnimation();
		var ms = win.buttons.members;
		var last = ms[ms.length - 1];
		if (last == null) return;
		if (last.valid) ed.playAnimation(last.anim);
		select(last.anim);
	}

	function delAnim() {
		var b = curBtn();
		if (b == null) return;
		win.deleteAnimation(b);
		var first = win.buttons.members.length > 0 ? win.buttons.members[0].anim : null;
		if (first != null) {
			if (win.animButtons.get(first) != null && win.animButtons.get(first).valid) ed.playAnimation(first);
			select(first);
		}
	}

	/** Rellena el formulario con la animacion indicada. */
	public function select(name:String) {
		cur = name;
		var b = curBtn();
		if (b == null) return;
		var d = b.data;
		nameLabel.text = name;
		nameBox.label.text = d.name;
		prefixBox.label.text = d.anim == null ? "" : d.anim;
		indicesBox.label.text = CoolUtil.formatNumberRange(d.indices == null ? [] : d.indices, ", ");
		offX.value = d.x;
		offY.value = d.y;
		fpsStep.value = d.fps;
		loopBox.checked = d.loop;
	}

	public function place(nx:Float, ny:Float) {
		x = nx; y = ny;
		header.setPosition(x, y);
		headerText.setPosition(x + 10, y + 2);
		body.setPosition(x, y + 22);

		var py = y + 22 + 6;
		prevBtn.setPosition(x + 8, py);
		nextBtn.setPosition(x + width - 52, py);
		nameLabel.setPosition(x + 60, py + 10);

		py += 46;
		addBtn.setPosition(x + 8, py);
		delBtn.setPosition(x + 8 + 104, py);
		ghostBtn.setPosition(x + 8 + 208, py);

		py += 40 + 16;
		put(nameBox, x + 12, py);
		py += 44;
		put(prefixBox, x + 12, py);
		py += 44;
		put(indicesBox, x + 12, py);
		py += 44;
		put(offX, x + 12, py);
		var third = (width - 24) / 3;
		put(offY, x + 12 + third, py);
		put(fpsStep, x + 12 + third * 2, py);
		loopBox.setPosition(x + 12, py + 38);
	}

	function put(ui:UISprite, px:Float, py:Float) {
		ui.setPosition(px, py);
		var l = labelOf.get(ui);
		if (l != null) l.setPosition(px, py - 14);
	}

	public function update() {
		if (ed.characterFakeAnim != lastFake) {
			lastFake = ed.characterFakeAnim;
			if (lastFake != null && win.animButtons.exists(lastFake)) select(lastFake);
		} else if (cur == null && win.animsList.length > 0)
			select(win.animsList[0]);
	}
}
