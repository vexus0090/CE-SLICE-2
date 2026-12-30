package funkin.backend.vslice.api;

import funkin.game.StrumLine;
import hscript.IHScriptCustomBehaviour;

/**
 * `PlayState.instance.playerStrumline` / `opponentStrumline` de V-Slice. Los campos que los scripts escriben
 * (`visible`, `alpha`) se reenvian a la strumline real de Codename; el resto se expone con los nombres de V-Slice.
 */
class VSStrumline implements IHScriptCustomBehaviour {
	public var raw:StrumLine;
	var __alpha:Float = 1;

	public function new(sl:StrumLine) {
		raw = sl;
	}

	public function hget(name:String):Dynamic {
		switch (name) {
			case "alpha": return __alpha;
			case "raw", "codename": return raw;
			case "getByIndex": return function(i:Int) return raw.members[i];
			case "strumlineNotes": return {members: raw.members.copy(), length: raw.members.length};
			case "notes": return raw.notes;
			case "noteStyle": return {id: "funkin"};
			case "strumlineScale": return {x: 1.0, y: 1.0};
			case "noteSplashes", "noteHoldCovers": return {clear: function() {}};
			case "holdNotes": return {members: []}; // Codename ya mantiene el canto durante los sustains
			// V-Slice: los miembros son grupos (flechas, notas, fondo...). Aqui son las propias flechas: se devuelve vacio para que
			// los scripts que ocultan "todo menos las flechas" no oculten las flechas.
			case "members": return [];
		}
		return Reflect.getProperty(raw, name);
	}

	public function hset(name:String, val:Dynamic):Dynamic {
		switch (name) {
			case "scrollSpeed":
				for (m in raw.members) m.scrollSpeed = val;
				return val;
			case "alpha":
				__alpha = Std.parseFloat(Std.string(val));
				for (m in raw.members) m.alpha = __alpha;
				return val;
			case "noteStyle", "strumlineScale", "raw", "codename", "strumlineNotes", "notes", "holdNotes": return val;
		}
		Reflect.setProperty(raw, name, val);
		return val;
	}
}
