package funkin.backend.vslice.api;

/**
 * `funkin.play.song.Song` de V-Slice: los `.hxc` de cancion extienden esto (`super("id")`). Solo corre en esa cancion.
 * Los handlers se redeclaran aqui porque el soporte de `super.onXxx()` de los scripts solo ve los metodos declarados en la clase
 * que se extiende directamente (si no, `super.onSongStart(event)` da "Null Object Reference").
 */
class Song extends Module {
	public function new(id:String) {
		super(id, 1000);
		this.songId = id;
	}

	override public function onCreate(event:ScriptEvent):Void super.onCreate(event);
	override public function onDestroy(event:ScriptEvent):Void super.onDestroy(event);
	override public function onUpdate(event:ScriptEvent):Void super.onUpdate(event);
	override public function onPause(event:ScriptEvent):Void super.onPause(event);
	override public function onResume(event:ScriptEvent):Void super.onResume(event);
	override public function onSongLoaded(event:ScriptEvent):Void super.onSongLoaded(event);
	override public function onSongStart(event:ScriptEvent):Void super.onSongStart(event);
	override public function onSongEnd(event:ScriptEvent):Void super.onSongEnd(event);
	override public function onSongRetry(event:ScriptEvent):Void super.onSongRetry(event);
	override public function onGameOver(event:ScriptEvent):Void super.onGameOver(event);
	override public function onBeatHit(event:ScriptEvent):Void super.onBeatHit(event);
	override public function onStepHit(event:ScriptEvent):Void super.onStepHit(event);
	override public function onNoteIncoming(event:ScriptEvent):Void super.onNoteIncoming(event);
	override public function onNoteHit(event:ScriptEvent):Void super.onNoteHit(event);
	override public function onNoteMiss(event:ScriptEvent):Void super.onNoteMiss(event);
	override public function onNoteGhostMiss(event:ScriptEvent):Void super.onNoteGhostMiss(event);
	override public function onCountdownStart(event:ScriptEvent):Void super.onCountdownStart(event);
	override public function onCountdownStep(event:ScriptEvent):Void super.onCountdownStep(event);
	override public function onCountdownEnd(event:ScriptEvent):Void super.onCountdownEnd(event);
	override public function onSongEvent(event:ScriptEvent):Void super.onSongEvent(event);
	override public function onStateChangeBegin(event:ScriptEvent):Void super.onStateChangeBegin(event);
	override public function onStateChangeEnd(event:ScriptEvent):Void super.onStateChangeEnd(event);
	override public function onSubStateOpenBegin(event:ScriptEvent):Void super.onSubStateOpenBegin(event);
	override public function onSubStateOpenEnd(event:ScriptEvent):Void super.onSubStateOpenEnd(event);
	override public function onSubStateCloseBegin(event:ScriptEvent):Void super.onSubStateCloseBegin(event);
	override public function onSubStateCloseEnd(event:ScriptEvent):Void super.onSubStateCloseEnd(event);
	override public function onFocusGained(event:ScriptEvent):Void super.onFocusGained(event);
	override public function onFocusLost(event:ScriptEvent):Void super.onFocusLost(event);
}
