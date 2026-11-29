package funkin.mobile;

import openfl.Lib;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.events.TouchEvent;

/**
 * Punto morado tipo FNF Mobile: sigue los dedos (multitouch) y muestra una flecha hacia donde deslizas.
 * Se dibuja encima de todo, en todas las pantallas. Se activa en Opciones > Mobile > Touch Dot.
 */
class TouchDot {
	static inline var COLOR:Int = 0x8E92F0;
	static inline var ALPHA:Float = 0.6;
	static inline var FADE:Float = 0.05;
	static inline var ARROW_FADE:Float = 0.05;

	static var layer:Sprite;
	static var pts:Array<{id:Int, root:Sprite, arr:Sprite, x:Float, y:Float, vx:Float, vy:Float, down:Bool, a:Float, arrA:Float}> = [];
	static var ids:Array<Int> = [];
	static var pos:Array<{x:Float, y:Float}> = [];
	static var mouseDown:Bool = false;
	static var inited:Bool = false;

	public static function init() {
		if (inited) return;
		inited = true;
		var stage = Lib.current.stage;
		if (stage == null) return;
		layer = new Sprite();
		layer.mouseEnabled = false;
		layer.mouseChildren = false;
		Lib.current.addChild(layer);
		stage.addEventListener(TouchEvent.TOUCH_BEGIN, onTouch, true);
		stage.addEventListener(TouchEvent.TOUCH_MOVE, onTouch, true);
		stage.addEventListener(TouchEvent.TOUCH_END, onTouch, true);
		stage.addEventListener(MouseEvent.MOUSE_DOWN, (_) -> mouseDown = true, true);
		stage.addEventListener(MouseEvent.MOUSE_UP, (_) -> mouseDown = false, true);
		stage.addEventListener(Event.ENTER_FRAME, frame);
	}

	/** Se llama al cambiar la opcion. */
	public static function refresh() {
		if (!Options.touchDot && layer != null) {
			for (p in pts) if (p.root.parent != null) p.root.parent.removeChild(p.root);
			pts = [];
		}
	}

	static function onTouch(e:TouchEvent) {
		var i = ids.indexOf(e.touchPointID);
		if (e.type == TouchEvent.TOUCH_END) {
			if (i >= 0) { ids.splice(i, 1); pos.splice(i, 1); }
			return;
		}
		if (i < 0) { ids.push(e.touchPointID); pos.push({x: e.stageX, y: e.stageY}); }
		else { pos[i].x = e.stageX; pos[i].y = e.stageY; }
	}

	static inline function radius():Float {
		var h = Lib.current.stage.stageHeight;
		return 23 * (h > 0 ? h / 720 : 1) * Options.touchDotSize / 100;
	}

	static function circle(r:Float):Sprite {
		var s = new Sprite();
		s.mouseEnabled = false;
		s.graphics.beginFill(COLOR, 1);
		s.graphics.drawCircle(0, 0, r);
		s.graphics.endFill();
		return s;
	}

	static function make(id:Int, x:Float, y:Float) {
		var r = radius();
		var root = circle(r);
		var arr = new Sprite();
		arr.mouseEnabled = false;
		arr.graphics.beginFill(COLOR, 1);
		var ax = r + 6;
		arr.graphics.moveTo(ax, -r * 1.3);
		arr.graphics.lineTo(ax + r * 0.8, 0);
		arr.graphics.lineTo(ax, r * 1.3);
		arr.graphics.lineTo(ax + r * 0.28, 0);
		arr.graphics.lineTo(ax, -r * 1.3);
		arr.graphics.endFill();
		arr.alpha = 0;
		root.addChild(arr);
		root.x = x;
		root.y = y;
		layer.addChild(root);
		return {id: id, root: root, arr: arr, x: x, y: y, vx: 0.0, vy: 0.0, down: true, a: 1.0, arrA: 0.0};
	}

	static function frame(_) {
		try {
			if (layer == null) return;
			if (Lib.current.getChildIndex(layer) != Lib.current.numChildren - 1) Lib.current.addChild(layer);
			var enabled = Options.touchDot;
			for (p in pts) p.down = false;
			if (enabled) {
				var active:Array<{id:Int, x:Float, y:Float}> = [for (i in 0...ids.length) {id: ids[i], x: pos[i].x, y: pos[i].y}];
				#if !mobile
				if (active.length == 0 && mouseDown) active.push({id: -1, x: Lib.current.stage.mouseX, y: Lib.current.stage.mouseY});
				#end
				for (ap in active) {
					var p = null;
					for (q in pts) if (q.id == ap.id) { p = q; break; }
					if (p == null) { p = make(ap.id, ap.x, ap.y); pts.push(p); }
					p.vx = p.vx * 0.6 + (ap.x - p.x) * 0.4;
					p.vy = p.vy * 0.6 + (ap.y - p.y) * 0.4;
					p.x = ap.x;
					p.y = ap.y;
					p.down = true;
					p.a = 1;
				}
			}
			var i = pts.length - 1;
			while (i >= 0) {
				var p = pts[i];
				if (!p.down) { p.a -= FADE; p.vx *= 0.85; p.vy *= 0.85; }
				if (p.a <= 0) {
					if (p.root.parent != null) p.root.parent.removeChild(p.root);
					pts.splice(i, 1);
				} else {
					p.root.x = p.x;
					p.root.y = p.y;
					p.root.alpha = p.a * ALPHA;
					if (p.vx * p.vx + p.vy * p.vy > 6.25) {
						p.arr.rotation = Math.atan2(p.vy, p.vx) * 180 / Math.PI;
						p.arrA = 1;
					}
					p.arrA = Math.max(0, p.arrA - ARROW_FADE);
					p.arr.alpha = p.arrA;
				}
				i--;
			}
		} catch (e) {}
	}
}
