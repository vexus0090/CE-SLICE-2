package funkin.backend.vslice.api;

import funkin.backend.system.Conductor;

/**
 * V-Slice `Conductor.instance` look-alike, backed by Codename's static Conductor.
 */
class VSConductor {
	public static var instance:VSConductor = new VSConductor();

	public function new() {}

	public var songPosition(get, never):Float;
	public var bpm(get, never):Float;
	public var currentStep(get, never):Int;
	public var currentBeat(get, never):Int;
	public var currentMeasure(get, never):Int;
	public var currentStepTime(get, never):Float;
	public var currentBeatTime(get, never):Float;
	public var stepLengthMs(get, never):Float;
	public var beatLengthMs(get, never):Float;
	public var measureLengthMs(get, never):Float;
	public var timeSignatureNumerator(get, never):Int;
	public var stepsPerMeasure(get, never):Int;
	public var beatsPerMeasure(get, never):Int;

	function get_songPosition():Float return Conductor.songPosition;
	function get_bpm():Float return Conductor.bpm;
	function get_currentStep():Int return Conductor.curStep;
	function get_currentBeat():Int return Conductor.curBeat;
	function get_currentMeasure():Int return Conductor.curMeasure;
	function get_currentStepTime():Float return Conductor.curStepFloat;
	function get_currentBeatTime():Float return Conductor.curBeatFloat;
	function get_stepLengthMs():Float return Conductor.stepCrochet;
	function get_beatLengthMs():Float return Conductor.crochet;
	function get_measureLengthMs():Float return Conductor.crochet * Conductor.beatsPerMeasure;
	function get_timeSignatureNumerator():Int return Std.int(Conductor.beatsPerMeasure);
	function get_stepsPerMeasure():Int return Std.int(Conductor.beatsPerMeasure * Conductor.stepsPerBeat);
	function get_beatsPerMeasure():Int return Std.int(Conductor.beatsPerMeasure);
}
