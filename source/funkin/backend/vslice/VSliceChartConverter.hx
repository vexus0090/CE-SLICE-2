package funkin.backend.vslice;

import funkin.backend.chart.Chart;
import funkin.backend.chart.ChartData;
import funkin.backend.chart.VSliceParser;
import funkin.backend.chart.VSliceParser.ChartDataWithInfo;
import haxe.Json;

/**
 * Converts V-Slice songs (metadata + chart json) into the Codename song files,
 * using the engine's own `VSliceParser` for the actual note/event conversion.
 */
class VSliceChartConverter {
	/**
	 * @param songId The V-Slice song id (also the Codename song folder name).
	 * @param variation Song variation ("" for the default one).
	 * @param out Receives `Codename path -> json text`.
	 */
	public static function convert(songId:String, variation:String, metaRaw:String, chartRaw:String, out:Map<String, String>):Void {
		var metaData:Dynamic = Json.parse(metaRaw);
		var chartData:Dynamic = Json.parse(chartRaw);

		var meta:ChartMetaData = {name: songId};
		var charts:Array<ChartDataWithInfo> = [];
		VSliceParser.parse(metaData, chartData, meta, charts, songId);

		var chars:Dynamic = (metaData.playData != null && metaData.playData.characters != null) ? metaData.playData.characters : {};

		// Instrumental: V-Slice uses "Inst-<instrumental>.ogg".
		var inst:String = chars.instrumental;
		if (inst != null && inst != "") meta.instSuffix = '-$inst';

		// Vocals: V-Slice has lists of vocal ids per side, Codename only supports one suffix per strumline.
		var playerVocals:Array<String> = chars.playerVocals;
		var opponentVocals:Array<String> = chars.opponentVocals;
		if (chars.opponent != null && meta.icon == null) meta.icon = chars.opponent;

		// en una variacion los archivos son "Voices-<personaje>-<variacion>.ogg"; y el Voices.ogg normal no debe sonar
		var variantSuffix = variation == "" ? "" : '-$variation';
		if (variation != "") meta.vocalsSuffix = variantSuffix;

		var folder = 'songs/$songId';
		var variantFolder = variation == "" ? "charts" : 'charts/$variation';

		for (c in charts) {
			for (sl in c.chart.strumLines) {
				if (sl.type == PLAYER && playerVocals != null && playerVocals.length > 0) sl.vocalsSuffix = '-${playerVocals[0]}$variantSuffix';
				else if (sl.type == OPPONENT && opponentVocals != null && opponentVocals.length > 0) sl.vocalsSuffix = '-${opponentVocals[0]}$variantSuffix';
			}
			var filtered = Chart.filterChartForSaving(c.chart, false, true, false);
			out.set('$folder/$variantFolder/${c.diffName}.json', Json.stringify(filtered));
		}

		var metaFile = variation == "" ? 'meta.json' : 'meta-$variation.json';
		out.set('$folder/$metaFile', Json.stringify(Chart.filterMetaForSaving(meta)));
	}
}
