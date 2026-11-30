package funkin.backend.vslice.api;

/**
 * V-Slice `funkin.modding.module.Module` look-alike. `.hxc` classes extend this.
 * Every handler receives a `ScriptEvent`.
 */
class Module {
	public var moduleId:String = "UNKNOWN";
	public var priority:Int = 1000;
	public var active:Bool = true;
	/** Si no es null, el modulo es un script de cancion y solo se llama en esa cancion. */
	public var songId:String = null;

	public function new(moduleId:String, priority:Int = 1000) {
		this.moduleId = moduleId;
		this.priority = priority;
	}

	public function onCreate(event:ScriptEvent):Void {}
	public function onDestroy(event:ScriptEvent):Void {}
	public function onUpdate(event:ScriptEvent):Void {}
	public function onPause(event:ScriptEvent):Void {}
	public function onResume(event:ScriptEvent):Void {}
	public function onSongLoaded(event:ScriptEvent):Void {}
	public function onSongStart(event:ScriptEvent):Void {}
	public function onSongEnd(event:ScriptEvent):Void {}
	public function onSongRetry(event:ScriptEvent):Void {}
	public function onGameOver(event:ScriptEvent):Void {}
	public function onBeatHit(event:ScriptEvent):Void {}
	public function onStepHit(event:ScriptEvent):Void {}
	public function onNoteIncoming(event:ScriptEvent):Void {}
	public function onNoteHit(event:ScriptEvent):Void {}
	public function onNoteMiss(event:ScriptEvent):Void {}
	public function onNoteGhostMiss(event:ScriptEvent):Void {}
	public function onCountdownStart(event:ScriptEvent):Void {}
	public function onCountdownStep(event:ScriptEvent):Void {}
	public function onCountdownEnd(event:ScriptEvent):Void {}
	public function onSongEvent(event:ScriptEvent):Void {}
	public function onStateChangeBegin(event:ScriptEvent):Void {}
	public function onStateChangeEnd(event:ScriptEvent):Void {}
	public function onSubStateOpenBegin(event:ScriptEvent):Void {}
	public function onSubStateOpenEnd(event:ScriptEvent):Void {}
	public function onSubStateCloseBegin(event:ScriptEvent):Void {}
	public function onSubStateCloseEnd(event:ScriptEvent):Void {}
	public function onFocusGained(event:ScriptEvent):Void {}
	public function onFocusLost(event:ScriptEvent):Void {}

	public function toString():String
		return 'Module($moduleId)';
}
