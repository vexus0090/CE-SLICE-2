package funkin.backend.vslice.api;

/**
 * V-Slice `funkin.play.event.SongEvent` look-alike.
 */
class SongEvent {
	public var id:String;

	public function new(id:String) {
		this.id = id;
	}

	public function handleEvent(data:SongEventData):Void {}
	public function getEventSchema():Dynamic return null;
	public function getTitle():String return id;
	public function getIconPath():String return null;
}

/**
 * V-Slice `SongEventData` look-alike: the event as placed in the chart.
 */
class SongEventData {
	public var time:Float = 0;
	public var eventKind:String;
	public var value:Dynamic;

	public function new(time:Float, eventKind:String, value:Dynamic) {
		this.time = time;
		this.eventKind = eventKind;
		this.value = value == null ? {} : value;
	}

	public function getStepTime():Float
		return funkin.backend.system.Conductor.getStepForTime(time);

	function field(key:String):Dynamic
		return (value == null || Std.isOfType(value, Array)) ? null : Reflect.field(value, key);

	public function getString(key:String):String {
		var v = field(key);
		return v == null ? null : Std.string(v);
	}

	public function getInt(key:String):Null<Int> {
		var v = field(key);
		if (v == null) return null;
		var f = Std.parseFloat(Std.string(v));
		return Math.isNaN(f) ? null : Std.int(f);
	}

	public function getFloat(key:String):Null<Float> {
		var v = field(key);
		if (v == null) return null;
		var f = Std.parseFloat(Std.string(v));
		return Math.isNaN(f) ? null : f;
	}

	public function getBool(key:String):Null<Bool> {
		var v = field(key);
		if (v == null) return null;
		if (Std.isOfType(v, Bool)) return v;
		var s = Std.string(v).toLowerCase();
		return s == "true" || s == "1";
	}

	public function getArray(key:String):Array<Dynamic> {
		var v = field(key);
		return Std.isOfType(v, Array) ? v : null;
	}

	public function getHandler():SongEvent return null;
}
