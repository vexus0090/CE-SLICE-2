package funkin.backend.vslice.api;

import flixel.util.FlxSignal;
import funkin.backend.system.Conductor;

/**
 * V-Slice `Conductor.instance` look-alike, backed by Codename's static Conductor.
 */
class VSConductor {
	public static var instance:VSConductor = new VSConductor();

	public var onStepHit:FlxSignal = new FlxSignal();
	public var onBeatHit:FlxSignal = new FlxSignal();
	public var onMeasureHit:FlxSignal = new FlxSignal();
	public var globalOffset:Int = 0;
	public var audioVisualOffset:Int = 0;
	public var instrumentalOffset:Float = 0;
	public var formatOffset:Float = 0;
	public var combinedOffset(get, never):Float;
	public var instrumentalOffsetSteps(get, never):Float;
	public var startingBPM(get, never):Float;
	public var timeSignatureDenominator(get, never):Int;
	public var currentMeasureTime(get, never):Float;
	public var currentTimeChange(get, never):Dynamic;

	/** Los signals de V-Slice no llevan argumentos: se enlazan una sola vez a los de Codename. */
	public function new() {
		try {
			Conductor.onStepHit.add(function(_:Int) onStepHit.dispatch());
			Conductor.onBeatHit.add(function(_:Int) onBeatHit.dispatch());
			Conductor.onMeasureHit.add(function(_:Int) onMeasureHit.dispatch());
		} catch (e:Dynamic) {}
	}

	function get_combinedOffset():Float return 0;
	function get_instrumentalOffsetSteps():Float return stepLengthMs == 0 ? 0 : instrumentalOffset / stepLengthMs;
	function get_startingBPM():Float return Conductor.startingBPM;
	function get_timeSignatureDenominator():Int return Std.int(Conductor.denominator);
	function get_currentMeasureTime():Float return Conductor.curMeasureFloat;
	function get_currentTimeChange():Dynamic return Conductor.curChange;

	public function getTimeChange(?ms:Float):Dynamic return Conductor.curChange;
	public function getStepTimeInMs(stepTime:Float):Float return stepTime * Conductor.stepCrochet;
	public function getBeatTimeInMs(beatTime:Float):Float return beatTime * Conductor.crochet;
	public function getMeasureTimeInMs(measureTime:Float):Float return measureTime * measureLengthMs;
	public function getTimeInSteps(ms:Float):Float return Conductor.getTimeInSteps(ms);
	public function getTimeInMeasures(ms:Float):Float return Conductor.getTimeInBeats(ms) / Conductor.beatsPerMeasure;
	public function getTimeWithDiff(?sound:Dynamic):Float return Conductor.songPosition;
	public function getTimeWithDelta(?delta:Float):Float return Conductor.songPosition;
	public function getTypeLengthAtMs(type:String, ?ms:Float):Float {
		return switch (type) {
			case "step": Conductor.stepCrochet;
			case "measure": measureLengthMs;
			default: Conductor.crochet;
		}
	}
	public function forceBPM(?bpm:Float):Void {}
	public function reset():Void {}
	public function update(?songPos:Float, ?applyOffsets:Bool, ?forceDispatch:Bool):Void {}
	public function mapTimeChanges(?changes:Dynamic):Void {}
	public function watchQuick(?c:Dynamic):Void {}
	public function stepHit():Bool return false;
	public function beatHit():Bool return false;
	public function measureHit():Bool return false;
	public function formatOffsetFn(?v:Float):Float return v == null ? 0 : v;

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
