package funkin.backend.scripting;

class ModState extends MusicBeatState {

	/**
	* Name of HScript file in assets/data/states.
	*/
	public static var lastName:String = null;
	/**
	* Last Optional extra data.
	*/
	public static var lastData:Dynamic = null;

	/**
	* Optional extra data.
	*/
	public var data:Dynamic = null;

	#if mobile
	/**
	 * Compatibilidad con mods de otros forks moviles (`touchPad.buttonM`, `touchPad.buttonE`...).
	 */
	public var touchPad:funkin.mobile.TouchPadShim;
	#end

	/**
	* ModState Constructor.
	* Inherits from MusicBeatState and allows the execution of an HScript from assets/data/states passed via parameters.
	*
	* @param _stateName Name or path to a HScript file from assets/data/states.
	* @param _data Optional extra Dynamic data passed from a previous state (JSON suggested).
	*/
	public function new(_stateName:String, ?_data:Dynamic) {
		if(_stateName != null && _stateName != lastName) {
			lastName = _stateName;
			lastData = null;
		}

		if(_data != null)
			lastData = _data;

		data = lastData;
		super(true, lastName);
		#if mobile
		touchPad = new funkin.mobile.TouchPadShim(this);
		#end
	}

	#if mobile
	/** Compatibilidad: mods de otros forks moviles llaman addTouchPad(dpad, acciones). Aqui ya hay boton de regreso, asi que no hace nada. */
	public function addTouchPad(?dpad:String, ?action:String):Void {}
	#end

	public override function createPost() {
		super.createPost();
		#if mobile
		addBackButton();
		#end
	}
}
