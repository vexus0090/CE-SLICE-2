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

	public static function attach(state:PlayState):Void {
		if (!VSNoteStyle.hasAny()) return;
		VSNoteStyle.clearOverrides();
		var s = new VSNoteSkinScript("assets/scripts/__vslice_noteskin__.hx");
		state.scripts.add(s);
	}

	/** estilo de la linea de flechas de esta nota/flecha (null = aspecto normal de Codename) */
	function styleOf(sl:Dynamic):VSNoteStyle {
		return VSNoteStyle.fetch(VSNoteStyle.styleIdFor(sl));
	}

	override function onCall(func:String, parameters:Array<Dynamic>):Dynamic {
		var e:Dynamic = parameters != null && parameters.length > 0 ? parameters[0] : null;
		if (e == null) return null;
		switch (func) {
			case "onNoteCreation":
				try {
					var note:funkin.game.Note = Reflect.field(e, "note");
					var st = styleOf(note.strumLine);
					if (st == null) return null;
					var strumID:Int = Reflect.field(e, "strumID");
					var scale:Float = Reflect.field(e, "noteScale");
					if (st.applyNote(note, strumID, scale)) cast(e, CancellableEvent).cancel();
				} catch (ex:Dynamic) { Logs.error('[V-Slice] notestyle (nota): ${Std.string(ex)}'); }
			case "onStrumCreation":
				try {
					var strum:funkin.game.Strum = Reflect.field(e, "strum");
					var st = styleOf(strum.strumLine);
					if (st == null) return null;
					var strumID:Int = Reflect.field(e, "strumID");
					var sl = strum.strumLine;
					if (st.applyStrum(strum, strumID, sl == null ? 1 : sl.strumScale)) cast(e, CancellableEvent).cancel();
				} catch (ex:Dynamic) { Logs.error('[V-Slice] notestyle (flecha): ${Std.string(ex)}'); }
		}
		return null;
	}
}
