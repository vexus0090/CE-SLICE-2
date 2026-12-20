package funkin.editors.character;

import flixel.FlxBasic;
import funkin.editors.ui.UITopMenu.UITopMenuButton;

/**
 * Barra de arriba tactil, igual a la del chart editor de CE-SLICE (48 px de alto, botones grandes).
 * Toma las opciones del UITopMenu original (que se oculta) y abre sus menus al tocar cada boton.
 */
class NovaTopBar {
	public static inline var H:Int = 48;
	public static inline var TEXT:Int = 20;

	public var items:Array<FlxBasic> = [];
	public var btns:Array<UIButton> = [];

	var bg:UISliceSprite;
	var menu:UITopMenu;
	var state:UIState;
	var openIdx:Int = -1;

	public function new(state:UIState, menu:UITopMenu) {
		this.state = state;
		this.menu = menu;

		bg = new UISliceSprite(0, 0, FlxG.width, H, "editors/ui/inputbox");
		bg.color = 0xFF26262E;
		bg.scrollFactor.set(0, 0);
		items.push(bg);

		var x:Float = 6;
		for (i in 0...menu.members.length) {
			var mb:UITopMenuButton = cast menu.members[i];
			var label:String = mb.label.text;
			var w:Int = Std.int(28 + label.length * (TEXT * 0.7));
			var idx = i;
			var b = new UIButton(x, 4, label, () -> open(idx), w, H - 8);
			b.field.size = TEXT;
			b.scrollFactor.set(0, 0);
			btns.push(b);
			items.push(b);
			x += w + 6;
		}
		menu.visible = false;
		menu.active = false;
	}

	function open(i:Int) {
		var wasOpen = state.curContextMenu != null && openIdx == i;
		try state.closeCurrentContextMenu() catch (e) {}
		if (wasOpen) {
			openIdx = -1;
			return;
		}
		var mb:UITopMenuButton = cast menu.members[i];
		if (mb == null || mb.contextMenu == null) return;
		var b = btns[i];
		state.openContextMenu(mb.contextMenu, null, b.x, H, Std.int(Math.max(b.bWidth, 240)));
		openIdx = i;
	}

	public function resize() {
		bg.bWidth = FlxG.width;
	}
}
