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

	/** `module.scriptGet("campo")` de V-Slice: lee una variable del propio script. */
	public function scriptGet(name:String):Dynamic {
		var d:Dynamic = this;
		try { return d.hget(name); } catch (e:Dynamic) {}
		try { return Reflect.getProperty(this, name); } catch (e:Dynamic) {}
		return null;
	}

	public function scriptSet(name:String, value:Dynamic):Dynamic {
		var d:Dynamic = this;
		try { return d.hset(name, value); } catch (e:Dynamic) {}
		try { Reflect.setProperty(this, name, value); } catch (e:Dynamic) {}
		return value;
	}

	public function scriptCall(name:String, ?args:Array<Dynamic>):Dynamic {
		var f:Dynamic = scriptGet(name);
		if (f == null || !Reflect.isFunction(f)) return null;
		try { return Reflect.callMethod(null, f, args == null ? [] : args); } catch (e:Dynamic) {
			Logs.error('[V-Slice] scriptCall "$name" en "$moduleId": ${Std.string(e)}');
		}
		return null;
	}

	public function scriptHas(name:String):Bool return scriptGet(name) != null;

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
	public function showCountdownGraphic(index:Dynamic):Void {}
	public function onCountdownGraphic(event:ScriptEvent):Void {}

	public function toString():String
		return 'Module($moduleId)';
}
