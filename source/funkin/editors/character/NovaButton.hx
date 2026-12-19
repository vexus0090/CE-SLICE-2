package funkin.editors.character;

import flixel.graphics.frames.FlxAtlasFrames;

/** Boton hecho con un frame del atlas de Nova (assets/images/editors/nova/nova_ui_atlas). */
class NovaButton extends FlxSprite {
	static var atlas:FlxAtlasFrames;

	public var onClick:Void->Void;
	public var uiCam:FlxCamera;
	var p:FlxPoint = FlxPoint.get();

	public function new(frame:String, ?w:Int, ?h:Int, ?onClick:Void->Void) {
		super();
		if (atlas == null) atlas = Paths.getSparrowAtlas("editors/nova/nova_ui_atlas");
		frames = atlas;
		animation.frameName = frame;
		updateHitbox();
		if (w != null && h != null) {
			setGraphicSize(w, h);
			updateHitbox();
		}
		this.onClick = onClick;
		scrollFactor.set();
	}

	public function setFrame(frame:String)
		animation.frameName = frame;

	public override function update(elapsed:Float) {
		super.update(elapsed);
		if (!visible || uiCam == null) return;
		if (FlxG.mouse.justPressed) {
			FlxG.mouse.getWorldPosition(uiCam, p);
			if (overlapsPoint(p) && onClick != null) onClick();
		}
	}

	public override function destroy() {
		p.put();
		super.destroy();
	}
}
