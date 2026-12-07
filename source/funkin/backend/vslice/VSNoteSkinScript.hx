package funkin.backend.vslice;

import funkin.backend.scripting.Script;
import funkin.backend.scripting.events.CancellableEvent;
import funkin.backend.vslice.api.VSNoteStyle;
import funkin.game.PlayState;

/**
 * Aplica los estilos de notas de V-Slice (`data/notestyles/*.json`) a las notas y flechas que crea Codename.
 * Funciona aunque el mod no tenga ningun script .hxc.
 */
class VSNoteSkinScript extends Script {
	var style:VSNoteStyle = null;
	var checked:Bool = false;

	public static function attach(state:PlayState):Void {
		if (!VSNoteStyle.hasAny()) return;
		var s = new VSNoteSkinScript("assets/scripts/__vslice_noteskin__.hx");
		state.scripts.add(s);
	}

	function resolve():VSNoteStyle {
		if (checked) return style;
		checked = true;
		var id:String = VSNoteStyle.songStyleId();
		style = VSNoteStyle.fetch(id);
		if (style != null) {
			VSNoteStyle.current = id;
			Logs.trace('[V-Slice] estilo de notas "$id"', VERBOSE);
		}
		return style;
	}

	override function onCall(func:String, parameters:Array<Dynamic>):Dynamic {
		var e:Dynamic = parameters != null && parameters.length > 0 ? parameters[0] : null;
		if (e == null) return null;
		switch (func) {
			case "onNoteCreation":
				var st = resolve();
				if (st == null) return null;
				try {
					var note:funkin.game.Note = Reflect.field(e, "note");
					var strumID:Int = Reflect.field(e, "strumID");
					var scale:Float = Reflect.field(e, "noteScale");
					if (st.applyNote(note, strumID, scale)) cast(e, CancellableEvent).cancel();
				} catch (ex:Dynamic) { Logs.error('[V-Slice] notestyle (nota): ${Std.string(ex)}'); }
			case "onStrumCreation":
				var st = resolve();
				if (st == null) return null;
				try {
					var strum:funkin.game.Strum = Reflect.field(e, "strum");
					var strumID:Int = Reflect.field(e, "strumID");
					var sl = strum.strumLine;
					if (st.applyStrum(strum, strumID, sl == null ? 1 : sl.strumScale)) cast(e, CancellableEvent).cancel();
				} catch (ex:Dynamic) { Logs.error('[V-Slice] notestyle (flecha): ${Std.string(ex)}'); }
		}
		return null;
	}
}
