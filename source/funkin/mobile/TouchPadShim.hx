package funkin.mobile;

import funkin.backend.MusicBeatState;

/**
 * Boton "vacio": nunca se pulsa. Evita errores en scripts de mods hechos para otros forks moviles.
 */
class TouchPadStubButton
{
	public var justPressed:Bool = false;
	public var pressed:Bool = false;
	public var justReleased:Bool = false;
	public var released:Bool = true;
	public var visible:Bool = false;
	public var alpha:Float = 0;
	public var x:Float = 0;
	public var y:Float = 0;

	public function new() {}
}

/**
 * Compatibilidad con scripts de mods que usan `touchPad.buttonM` / `touchPad.buttonE` (otros forks moviles).
 * M = cambiar de mod, E = editores. Los botones reales se crean solo al usarlos por primera vez.
 * Cualquier otro boton (A, B, UP...) es un boton vacio que nunca se pulsa.
 */
class TouchPadShim
{
	var state:MusicBeatState;
	var m:MobileButton;
	var e:MobileButton;

	public var buttonM(get, never):Dynamic;
	public var buttonE(get, never):Dynamic;

	public var buttonA:TouchPadStubButton = new TouchPadStubButton();
	public var buttonB:TouchPadStubButton = new TouchPadStubButton();
	public var buttonC:TouchPadStubButton = new TouchPadStubButton();
	public var buttonD:TouchPadStubButton = new TouchPadStubButton();
	public var buttonF:TouchPadStubButton = new TouchPadStubButton();
	public var buttonG:TouchPadStubButton = new TouchPadStubButton();
	public var buttonV:TouchPadStubButton = new TouchPadStubButton();
	public var buttonX:TouchPadStubButton = new TouchPadStubButton();
	public var buttonY:TouchPadStubButton = new TouchPadStubButton();
	public var buttonZ:TouchPadStubButton = new TouchPadStubButton();
	public var buttonUp:TouchPadStubButton = new TouchPadStubButton();
	public var buttonDown:TouchPadStubButton = new TouchPadStubButton();
	public var buttonLeft:TouchPadStubButton = new TouchPadStubButton();
	public var buttonRight:TouchPadStubButton = new TouchPadStubButton();

	public function new(state:MusicBeatState)
	{
		this.state = state;
	}

	function get_buttonM():Dynamic
	{
		if (m == null && state != null)
		{
			m = MobileButton.createMods(state.createMobileCamera());
			state.add(m);
		}
		if (m != null)
			return m;
		return new TouchPadStubButton();
	}

	function get_buttonE():Dynamic
	{
		if (e == null && state != null)
		{
			e = MobileButton.createEditor(state.createMobileCamera());
			state.add(e);
		}
		if (e != null)
			return e;
		return new TouchPadStubButton();
	}
}
