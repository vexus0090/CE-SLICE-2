package funkin.backend.vslice.api;

/**
 * V-Slice `funkin.play.notes.notekind.NoteKind` look-alike.
 */
class NoteKind {
	/** tipo de nota -> notestyle con el que se dibuja */
	public static var styles:Map<String, String> = [];

	public var noteKind:String;
	public var suffix:String = "";
	public var description:String;
	public var noteStyleId:String;
	public var params:Array<Dynamic>;

	public function new(noteKind:String, description:String = "", ?noteStyleId:String, ?params:Array<Dynamic>, ?extra1:Dynamic, ?extra2:Dynamic, ?extra3:Dynamic) {
		this.noteKind = noteKind;
		this.description = description;
		this.noteStyleId = noteStyleId;
		if (noteStyleId != null) styles.set(noteKind, noteStyleId);
		this.params = params == null ? [] : params;
	}

	public function onNoteIncoming(event:ScriptEvent):Void {}
	public function onNoteHit(event:ScriptEvent):Void {}
	public function onNoteMiss(event:ScriptEvent):Void {}
	public function onNoteGhostMiss(event:ScriptEvent):Void {}
}
