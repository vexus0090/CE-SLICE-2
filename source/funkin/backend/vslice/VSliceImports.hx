package funkin.backend.vslice;

import funkin.backend.vslice.api.*;
import funkin.backend.vslice.api.SongEvent.SongEventData;
import funkin.backend.vslice.api.VSPlayState.VSStage;
import hscript.Interp;

using StringTools;

/**
 * Resolves V-Slice class imports (`import funkin.modding.module.Module;`) found in `.hxc` scripts to their Codename look-alikes.
 */
class VSliceImports {
	public static var aliases:Map<String, Class<Dynamic>> = [
		"funkin.modding.module.Module" => Module,
		"funkin.play.event.SongEvent" => SongEvent,
		"funkin.data.song.SongData.SongEventData" => SongEventData,
		"funkin.play.notes.notekind.NoteKind" => NoteKind,
		"funkin.modding.events.ScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEvent.UpdateScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEvent.SongTimeScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEvent.NoteScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEvent.HitNoteScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEvent.SongEventScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEvent.CountdownScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEventDispatcher" => ScriptEvent,
		"funkin.play.PlayState" => VSPlayState,
		"funkin.Conductor" => VSConductor,
		"funkin.play.stage.Stage" => VSStage,
		"funkin.graphics.FunkinSprite" => VSFunkinSprite,
		"funkin.Paths" => funkin.backend.assets.Paths,
	];

	/**
	 * @return Whether the import was handled.
	 */
	public static function tryImport(cl:Array<String>, ?asName:String, ?isWildcard:Bool, interp:Interp):Bool {
		if (isWildcard == true) {
			var pack = cl.filter(s -> s != "*").join(".") + ".";
			var found = false;
			for (key => cls in aliases) if (key.startsWith(pack) && key.substr(pack.length).indexOf(".") == -1) {
				interp.variables.set(key.substr(pack.length), cls);
				found = true;
			}
			return found;
		}

		var full = cl.join(".");
		var cls = aliases.get(full);
		if (cls == null) return false;
		interp.variables.set(asName != null ? asName : cl[cl.length - 1], cls);
		return true;
	}
}
