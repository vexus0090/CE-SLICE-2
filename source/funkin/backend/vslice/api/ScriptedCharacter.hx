package funkin.backend.vslice.api;

import funkin.game.Character;
import funkin.game.PlayState;

/**
 * Stand-in for V-Slice `SparrowCharacter` / `MultiSparrowCharacter` / `PackerCharacter` when a .hxc extends them.
 * Es un Module (recibe los mismos eventos) cuyo `this` representa al personaje con ese id en pantalla.
 */
class ScriptedCharacter extends Module {
	public var characterId:String;
	public var isDead:Bool = false;

	/** Lo pone en true la version base de onNoteHit/onNoteMiss. Si el script la reemplaza sin llamar a `super`, el personaje no canta ni falla (ver VSliceScript.dispatchNote). */
	public var noteHitSuper:Bool = false;
	public var noteMissSuper:Bool = false;

	override public function onNoteHit(event:ScriptEvent):Void {
		noteHitSuper = true;
	}

	override public function onNoteMiss(event:ScriptEvent):Void {
		noteMissSuper = true;
	}

	public function new(id:String) {
		super('char:' + id);
		characterId = id;
	}

	/** Personaje de Codename con este id (puede cambiar por Character Change). */
	public function target():Character {
		var ps = PlayState.instance;
		if (ps == null) return null;
		for (sl in ps.strumLines.members) for (c in sl.characters) if (c != null && c.curCharacter == characterId) return c;
		return null;
	}

	public var shader(get, set):Dynamic;
	function get_shader():Dynamic { var t = target(); return t == null ? null : t.shader; }
	function set_shader(v:Dynamic):Dynamic { var t = target(); if (t != null) t.shader = v; return v; }

	public function playAnimation(name:String, restart:Bool = false, ignoreOther:Bool = false, reversed:Bool = false):Void {
		var t = target();
		if (t != null) t.playAnimation(name, restart, ignoreOther, reversed);
	}
}
