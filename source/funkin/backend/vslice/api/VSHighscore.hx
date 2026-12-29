package funkin.backend.vslice.api;

/** `funkin.Highscore` de V-Slice: solo el conteo de la partida actual (`tallies`). */
class VSHighscore {
	public static var tallies:Dynamic = empty();

	static function empty():Dynamic
		return {sick: 0, good: 0, bad: 0, shit: 0, missed: 0, combo: 0, maxCombo: 0, totalNotes: 0, totalNotesHit: 0};

	public static function reset():Void
		tallies = empty();

	public static function hit(rating:String):Void {
		switch (rating) {
			case "sick": tallies.sick++;
			case "good": tallies.good++;
			case "bad": tallies.bad++;
			case "shit": tallies.shit++;
		}
		tallies.totalNotes++;
		tallies.totalNotesHit++;
		tallies.combo++;
		if (tallies.combo > tallies.maxCombo) tallies.maxCombo = tallies.combo;
	}

	public static function miss():Void {
		tallies.missed++;
		tallies.totalNotes++;
		tallies.combo = 0;
	}
}
