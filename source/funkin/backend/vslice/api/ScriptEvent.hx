package funkin.backend.vslice.api;

/**
 * One class standing in for every V-Slice `*ScriptEvent`.
 * Fields that don't apply to an event type are just left at their defaults.
 */
class ScriptEvent {
	public var type:String;
	public var cancelable:Bool = true;
	public var eventCanceled:Bool = false;
	public var shouldPropagate:Bool = true;

	// UpdateScriptEvent
	public var elapsed:Float = 0;
	// SongTimeScriptEvent
	public var beat:Int = 0;
	public var step:Int = 0;
	// NoteScriptEvent
	public var note:Dynamic = null;
	public var comboCount:Int = 0;
	public var healthChange:Float = 0;
	public var judgement:String = null;
	public var score:Int = 0;
	public var isComboBreak:Bool = false;
	public var playSound:Bool = true;
	// SongEventScriptEvent
	public var data:Dynamic = null;
	public var eventData:Dynamic = null;
	public var event:Dynamic = null;
	// anything else a script may want to read
	public var raw:Dynamic = null;
	/** SongLoadScriptEvent.events: eventos del chart. */
	public var events:Array<Dynamic> = [];

	public function new(type:String = "") {
		this.type = type;
	}

	public function cancelEvent():Void {
		if (cancelable) eventCanceled = true;
	}

	public function cancel():Void
		cancelEvent();

	public function stopPropagation():Void
		shouldPropagate = false;

	public function toString():String
		return 'ScriptEvent($type)';
}
