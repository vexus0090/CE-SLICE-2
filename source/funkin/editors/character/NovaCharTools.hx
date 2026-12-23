package funkin.editors.character;

/**
 * Herramientas tactiles del Character Editor (esquina izquierda):
 * deshacer/rehacer, centrar, zoom +/- y flechas para mover el offset de la animacion 1 px.
 */
class NovaCharTools {
	public var items:Array<FlxSprite> = [];
	public var x:Float = 0;
	public var y:Float = 0;
	public var width:Int = 3 * 48 + 2 * 4;
	public var height:Int = 4 * 44 + 3 * 4;

	var ed:CharacterEditor;
	var btns:Array<{b:UIButton, s:FlxSprite, c:Int, r:Int}> = [];

	public function new(ed:CharacterEditor) {
		this.ed = ed;
		mk("izq", 0, 0, () -> ed.undoTool());
		mk("der", 1, 0, () -> ed.redoTool());
		mk("centrar", 2, 0, () -> ed.centerTool());
		mk("menos", 0, 1, () -> ed.zoomTool(-0.25));
		mk("anadir", 1, 1, () -> ed.zoomTool(0.25));
		mk("arriba", 1, 2, () -> ed.nudgeTool(0, -1));
		mk("izq", 0, 3, () -> ed.nudgeTool(-1, 0));
		mk("abajo", 1, 3, () -> ed.nudgeTool(0, 1));
		mk("der", 2, 3, () -> ed.nudgeTool(1, 0));
	}

	function mk(ic:String, c:Int, r:Int, cb:Void->Void) {
		var b = new UIButton(0, 0, null, cb, 48, 44);
		var s = new FlxSprite().loadGraphic(Paths.image("gamebanana/ic_" + ic));
		s.setGraphicSize(26, 26);
		s.updateHitbox();
		items.push(b); items.push(s);
		btns.push({b: b, s: s, c: c, r: r});
	}

	public function place(nx:Float, ny:Float) {
		x = nx; y = ny;
		for (e in btns) {
			var px = x + e.c * 52;
			var py = y + e.r * 48;
			e.b.setPosition(px, py);
			e.s.setPosition(px + (48 - e.s.width) / 2, py + (44 - e.s.height) / 2);
		}
	}
}
