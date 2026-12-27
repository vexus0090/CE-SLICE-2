package funkin.backend.psych;

import haxe.Json;

using StringTools;

/** Convertidores json de Psych -> formatos de Codename (solo texto, sin dependencias del motor). */
class PsychConverters {
	static inline function num(v:Dynamic, def:Float):Float
		return (v is Float || v is Int) ? (v : Float) : def;

	static function at(v:Dynamic, i:Int, def:Float = 0):Float
		return (v is Array) ? num((v : Array<Dynamic>)[i], def) : def;

	static function el(name:String, atts:Array<Array<Dynamic>>):Xml {
		var x = Xml.createElement(name);
		for (a in atts) x.set(a[0], Std.string(a[1]));
		return x;
	}

	public static function characterToXml(raw:String, id:String):String {
		var d:Dynamic = Json.parse(raw);
		var scale = num(d.scale, 1);
		var playerSide:Bool = d.flip_x == true;

		var images = [for (s in Std.string(d.image).split(",")) s.trim()];
		var main = images[0];
		var sprite = main.startsWith("characters/") ? main.substr("characters/".length) : "../" + main;

		var x = el("character", [
			["psych", true], ["flipX", playerSide], ["sprite", sprite], ["scale", scale],
			["x", at(d.position, 0)], ["y", at(d.position, 1)],
			// camera_position crudo; Character lo resta si juega de jugador
			["camx", at(d.camera_position, 0)], ["camy", at(d.camera_position, 1)],
			["icon", d.healthicon != null ? d.healthicon : id], ["holdTime", num(d.sing_duration, 4)]
		]);
		if (d.no_antialiasing == true) x.set("antialiasing", "false");
		if (d.healthbar_colors is Array)
			x.set("color", "#" + [for (i in 0...3) StringTools.hex(Std.int(at(d.healthbar_colors, i)), 2)].join(""));
		for (i in 1...images.length) {
			var s = Xml.createElement("sheet");
			s.addChild(Xml.createPCData(images[i]));
			x.addChild(s);
		}

		var anims:Array<Dynamic> = (d.animations is Array) ? d.animations : [];
		for (a in anims) {
			if (a.anim == null || Std.string(a.anim) == "") continue; // animaciones sin nombre (cumball.json) rompen la carga del personaje
			// cne-flixel escala los offsets con el sprite; Psych no
			var n = el("anim", [
				["name", a.anim], ["anim", a.name], ["fps", num(a.fps, 24)], ["loop", a.loop == true],
				["x", at(a.offsets, 0) / scale], ["y", at(a.offsets, 1) / scale]
			]);
			var ind:Array<Dynamic> = (a.indices is Array) ? a.indices : null;
			if (ind != null && ind.length > 0) n.set("indices", ind.join(","));
			x.addChild(n);
		}
		return x.toString();
	}

	public static function stageToXml(raw:String, id:String):String {
		var d:Dynamic = Json.parse(raw);
		var root = el("stage", [["name", id], ["zoom", num(d.defaultZoom, 0.9)]]);
		var list:Array<Array<Dynamic>> = [
			["girlfriend", d.girlfriend, d.camera_girlfriend, 400, 130],
			["dad", d.opponent, d.camera_opponent, 100, 100],
			["boyfriend", d.boyfriend, d.camera_boyfriend, 770, 100]
		];
		for (c in list) {
			var n = el(c[0], [
				["x", at(c[1], 0, c[3])], ["y", at(c[1], 1, c[4])],
				["camxoffset", at(c[2], 0)], ["camyoffset", at(c[2], 1)]
			]);
			if (c[0] == "girlfriend" && d.hide_girlfriend == true) n.set("alpha", "0");
			root.addChild(n);
		}
		return root.toString();
	}

	/** Junta los eventos del chart y de events.json en el formato de Codename. */
	public static function events(chartRaw:String, eventsRaw:Null<String>):String {
		var out:Array<Dynamic> = [];
		for (raw in [chartRaw, eventsRaw]) {
			if (raw == null) continue;
			var d:Dynamic = Json.parse(raw);
			if (d.song != null && !(d.song is String)) d = d.song;
			var list:Array<Dynamic> = d.events;
			if (list != null) for (group in list) {
				var subs:Array<Dynamic> = group[1];
				for (e in subs)
					out.push({time: group[0], name: "Psych Event", params: [e[0], e[1], e[2]]});
			}
			// formato antiguo: el evento es una nota con direccion -1
			var sections:Array<Dynamic> = d.notes;
			if (sections != null) for (s in sections) {
				var notes:Array<Dynamic> = s.sectionNotes;
				if (notes != null) for (n in notes)
					if ((n[1] : Int) < 0) out.push({time: n[0], name: "Psych Event", params: [n[2], n[3], n[4]]});
			}
		}
		out.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
		return Json.stringify({events: out});
	}

	public static function weekToXml(raw:String, id:String):String {
		var d:Dynamic = Json.parse(raw);
		var root = el("week", [["name", d.storyName != null ? d.storyName : id]]);
		if (d.hideStoryMode == true) root.set("storyHidden", "true");
		var songs:Array<Dynamic> = d.songs;
		for (s in songs) {
			var n = Xml.createElement("song");
			n.addChild(Xml.createPCData(Std.string(s[0]).replace(" ", "-")));
			root.addChild(n);
		}
		var diffs = d.difficulties != null && Std.string(d.difficulties).trim() != "" ? Std.string(d.difficulties) : "Easy,Normal,Hard";
		for (diff in diffs.split(",")) root.addChild(el("difficulty", [["name", diff.trim().toLowerCase()]]));
		return root.toString();
	}
}
