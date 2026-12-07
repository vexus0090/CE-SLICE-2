package funkin.backend.vslice.api;

import funkin.game.Note;
import hscript.IHScriptCustomBehaviour;

/**
 * Nota que ven los scripts de V-Slice (`event.note`): `noteData` imita a SongNoteData y todo lo demas
 * (frames, animation, shader, updateHitbox...) se reenvia a la nota real de Codename.
 */
class VSNoteProxy implements IHScriptCustomBehaviour {
	public var codename:Note;
	var data:Dynamic;

	public function new(n:Note) {
		codename = n;
		var dir:Int = Std.int(n.noteData);
		var kind:String = n.noteType;
		data = {
			kind: kind, time: n.strumTime, length: n.sustainLength,
			getDirection: () -> dir, direction: dir,
			getMustHitNote: () -> n.mustPress
		};
	}

	public function hget(name:String):Dynamic {
		switch (name) {
			case "noteData": return data;
			case "kind": return data.kind;
			case "direction": return data.direction;
			case "mayHit": return true;
			case "isHoldNote": return codename.isSustainNote;
			case "codename": return codename;
		}
		var v:Dynamic = Reflect.getProperty(codename, name);
		if (Reflect.isFunction(v)) return Reflect.makeVarArgs(function(args:Array<Dynamic>) return Reflect.callMethod(codename, v, args));
		return v;
	}

	public function hset(name:String, val:Dynamic):Dynamic {
		Reflect.setProperty(codename, name, val);
		return val;
	}
}
