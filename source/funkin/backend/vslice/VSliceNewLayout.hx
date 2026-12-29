package funkin.backend.vslice;

using StringTools;

/**
 * Traduce la distribucion nueva de mods (`gameplay/...`, `ui/...`) a las rutas clasicas de V-Slice.
 */
class VSliceNewLayout {
	/** Devuelve ruta clasica -> ruta real dentro del mod. Vacio si el mod usa la distribucion clasica. */
	public static function aliases(files:Array<String>):Map<String, String> {
		var out:Map<String, String> = [];
		for (f in files) {
			var parts = f.split("/");
			var root = parts[0].toLowerCase();
			if (parts.length < 2 || (root != "gameplay" && root != "ui")) continue;

			var name = parts[parts.length - 1];
			var dot = name.lastIndexOf(".");
			if (dot < 0) continue;
			var base = name.substr(0, dot);
			var ext = name.substr(dot + 1).toLowerCase();
			var kind = parts[1].toLowerCase();
			var short = parts.slice(1).join("/"); // sin "gameplay/" o "ui/"
			var inSong = root == "gameplay" && kind == "songs" && parts.length >= 4;

			switch (ext) {
				case "hxc":
					add(out, 'scripts/$f', f);
				case "json":
					add(out, 'data/$f', f); // Paths.json("gameplay/...")
					var owner = parts[parts.length - 2];
					if (inSong && parts.length == 4)
						add(out, 'data/songs/${parts[2]}/$name', f);
					else if (root == "gameplay" && (kind == "characters" || kind == "stages" || kind == "notestyles")
							&& (base == owner || parts.length == 3))
						add(out, 'data/$kind/$name', f);
					else if (f.toLowerCase().startsWith("ui/story-mode/levels/"))
						add(out, 'data/levels/$name', f);
					else {
						add(out, 'images/$f', f); // json de atlas
						add(out, 'images/$short', f);
					}
				case "ogg" | "mp3" | "wav":
					if (inSong && parts.length == 4)
						add(out, 'songs/${parts[2]}/$name', f);
					else {
						add(out, 'sounds/$f', f);
						add(out, 'sounds/$short', f);
					}
				case "mp4" | "webm":
					add(out, 'videos/$f', f);
					add(out, 'videos/$short', f);
				case "png" | "astc" | "xml" | "txt" | "size":
					add(out, 'images/$f', f);
					add(out, 'images/$short', f);
					if (kind == "characters") {
						add(out, 'images/characters/$f', f);
						add(out, 'images/characters/$short', f);
						if (base.startsWith("icon-")) add(out, 'images/icons/${name.substr(5)}', f);
					}
				default:
			}
		}
		return out;
	}

	static function add(out:Map<String, String>, path:String, real:String) {
		if (!out.exists(path)) out.set(path, real);
	}
}
