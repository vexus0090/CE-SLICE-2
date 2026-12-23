package funkin.editors.character;

// Modos: 1 = lapiz (editar personaje), 2 = camara (editar camara), 0 = bloqueo (solo mover el lienzo)
class CharacterDragModeWindow extends UISliceSprite {

	var dragModeText:UIText;

	var penButton:UIButton;
	var penIcon:FlxSprite;

	var camButton:UIButton;
	var camIcon:FlxSprite;

	var lockButton:UIButton;
	var lockIcon:FlxSprite;

	function mkIcon(path:String):FlxSprite {
		var s = new FlxSprite(0, 0).loadGraphic(Paths.image(path));
		s.setGraphicSize(24, 24);
		s.updateHitbox();
		s.antialiasing = false;
		return s;
	}

	public function new(x:Float, y:Float) {
		super(x, y, 420, 32, "editors/ui/inputbox");

		dragModeText = new UIText(x, y + this.bHeight / 2 - 7, 420, '');
		dragModeText.alignment = CENTER;
		members.push(dragModeText);

		penButton = new UIButton(0, 0, null, () -> {CharacterEditor.instance.setEditMode(1);}, 60, 32);
		penButton.frames = Paths.getFrames("editors/ui/grayscale-button");
		penButton.color = 0xFFFA9357;
		members.push(penButton);
		penIcon = mkIcon("editors/character/ic_lapiz");
		members.push(penIcon);

		camButton = new UIButton(0, 0, null, () -> {CharacterEditor.instance.setEditMode(2);}, 60, 32);
		camButton.frames = Paths.getFrames("editors/ui/grayscale-button");
		camButton.color = 0xFF00A0B9;
		members.push(camButton);
		camIcon = mkIcon("editors/character/ic_camara");
		members.push(camIcon);

		lockButton = new UIButton(0, 0, null, () -> {CharacterEditor.instance.setEditMode(0);}, 60, 32);
		lockButton.frames = Paths.getFrames("editors/ui/grayscale-button");
		lockButton.color = 0xFFAC3D3D;
		members.push(lockButton);
		lockIcon = new FlxSprite(0, 0).loadGraphic(Paths.image("editors/character/dragmode-icons"), true, 16, 12);
		lockIcon.animation.add("none", [3]);
		lockIcon.animation.play("none", true);
		lockIcon.scale.set(1.5, 1.5);
		lockIcon.antialiasing = false;
		members.push(lockIcon);

		alpha = 0.7;
		refreshText();
	}

	public function refreshText() {
		var m = CharacterEditor.instance == null ? 1 : CharacterEditor.instance.editMode;
		dragModeText.text = switch (m) {
			case 1: "Lapiz: arrastra el personaje";
			case 2: "Camara: arrastra la cruz de camara";
			default: "Bloqueo: solo mover el lienzo";
		}
		penIcon.alpha = m == 1 ? 1 : 0.5;
		camIcon.alpha = m == 2 ? 1 : 0.5;
		lockIcon.alpha = m == 0 ? 1 : 0.5;
	}

	public function updateButtonsPos() {
		dragModeText.follow(this, 0, this.bHeight / 2 - 8);

		penButton.follow(this, this.bWidth / 2 - ((penButton.bWidth + 5) * 3) / 2, -32 - 4);
		penIcon.follow(penButton, penButton.bWidth / 2 - penIcon.width / 2, penButton.bHeight / 2 - penIcon.height / 2);

		camButton.follow(penButton, camButton.bWidth + 5, 0);
		camIcon.follow(camButton, camButton.bWidth / 2 - camIcon.width / 2, camButton.bHeight / 2 - camIcon.height / 2);

		lockButton.follow(camButton, lockButton.bWidth + 5, 0);
		lockIcon.follow(lockButton, lockButton.bWidth / 2 - lockIcon.width / 2 - 1, lockButton.bHeight / 2 - lockIcon.height / 2);
	}

	public override function draw() {
		updateButtonsPos();
		super.draw();
	}
}
