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
		var s = new VSNoteSkinScript("assets/scripts/__vslice_noteskin__.hx");
		s.popups = findPopups();
		if (!VSNoteStyle.hasAny() && s.popups == null) return;
		VSNoteStyle.clearOverrides();
		state.scripts.add(s);
	}

	/** popups de rating/combo del mod: carpeta (termina en "/") y escalas */
	var popups:{prefix:String, rating:Null<Float>, num:Null<Float>, pixel:Bool};

	static function songStyle():VSNoteStyle
		return VSNoteStyle.fetch(VSNoteStyle.songStyleId());

	static function findPopups():{prefix:String, rating:Null<Float>, num:Null<Float>, pixel:Bool} {
		try {
			var st = songStyle();
			var sick:Dynamic = st == null ? null : st.asset("judgementSick");
			if (sick != null) {
				var path = clean(sick.assetPath);
				var prefix = path.substr(0, path.lastIndexOf("/") + 1);
				var num:Dynamic = st.asset("comboNumber0");
				if (usable(prefix))
					return {prefix: prefix, rating: sick.scale, num: num == null ? null : num.scale, pixel: sick.isPixel == true};
			}
			// mods sin notestyle que reemplazan las imagenes del juego base
			for (prefix in ["ui/popup/funkin/", "ui/popup/normal/", ""])
				if (usable(prefix)) return {prefix: prefix, rating: null, num: null, pixel: false};
		} catch (e:Dynamic) {}
		return null;
	}

	static function usable(prefix:String):Bool
		return Assets.exists(Paths.image(prefix + "sick")) && Assets.exists(Paths.image(prefix + "num0"));

	static function clean(p:Dynamic):String {
		var s = Std.string(p);
		return s.substr(s.indexOf(":") + 1);
	}

	/** imagen y sonido de la cuenta regresiva definidos en el notestyle */
	function countdown(e:Dynamic) {
		var st = songStyle();
		var index:Int = e.swagCounter;
		var kinds = ["countdownThree", "countdownTwo", "countdownOne", "countdownGo"];
		if (st == null || index < 0 || index >= kinds.length) return;
		var a:Dynamic = st.asset(kinds[index]);
		if (a == null) return;
		if (a.assetPath != null) {
			var image = clean(a.assetPath);
			if (Assets.exists(Paths.image(image))) {
				e.spritePath = image;
				if (a.scale != null) e.scale = a.scale;
				e.antialiasing = a.isPixel != true;
			}
		}
		if (a.data != null && a.data.audioPath != null) {
			var sound = clean(a.data.audioPath);
			if (Assets.exists(Paths.sound(sound))) e.soundPath = sound;
		}
	}

	/** estilo de la linea de flechas de esta nota/flecha (null = aspecto normal de Codename) */
	function styleOf(sl:Dynamic):VSNoteStyle {
		return VSNoteStyle.fetch(VSNoteStyle.styleIdFor(sl));
	}

	override function onCall(func:String, parameters:Array<Dynamic>):Dynamic {
		var e:Dynamic = parameters != null && parameters.length > 0 ? parameters[0] : null;
		if (e == null) return null;
		switch (func) {
			case "onCountdown":
				try countdown(e) catch (ex:Dynamic) { Logs.error('[V-Slice] notestyle (cuenta): ${Std.string(ex)}'); }
			case "onPlayerHit":
				if (popups != null) try {
					e.ratingPrefix = popups.prefix;
					if (popups.rating != null) e.ratingScale = popups.rating;
					if (popups.num != null) e.numScale = popups.num;
					if (popups.pixel) { e.ratingAntialiasing = false; e.numAntialiasing = false; }
				} catch (ex:Dynamic) { Logs.error('[V-Slice] popups: ${Std.string(ex)}'); }
			case "onNoteCreation":
				try {
					var note:funkin.game.Note = Reflect.field(e, "note");
					var st = styleOf(note.strumLine);
					// un tipo de nota puede traer su propia skin
					var kindStyle = funkin.backend.vslice.api.NoteKind.styles.get(Std.string(Reflect.field(e, "noteType")));
					if (kindStyle != null) {
						var own = VSNoteStyle.fetch(kindStyle);
						if (own != null) st = own;
					}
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
