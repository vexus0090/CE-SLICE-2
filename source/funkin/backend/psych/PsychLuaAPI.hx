package funkin.backend.psych;

#if PSYCH_LUA
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.backend.scripting.HScript;
import funkin.backend.scripting.Script;
import funkin.backend.shaders.FunkinShader;
import llua.Lua.Lua_helper;
import llua.State;

using StringTools;

/** Funciones de la API Lua de Psych usadas por los mods (subconjunto). */
class PsychLuaAPI {
	static var tweens:Map<String, FlxTween> = [];
	static var timers:Map<String, FlxTimer> = [];
	static var texts:Map<String, FlxText> = [];

	public static function clear() {
		tweens = [];
		timers = [];
		texts = [];
	}

	static inline function obj(tag:String):Dynamic
		return PsychProps.get(tag);

	static function color(c:String):FlxColor {
		c = c.trim();
		if (!c.startsWith("#") && !c.startsWith("0x")) c = "#" + c;
		var r = FlxColor.fromString(c);
		return r == null ? FlxColor.WHITE : r;
	}

	static function ease(name:String):Dynamic {
		if (name != null) {
			var n = name.trim().toLowerCase();
			for (f in Type.getClassFields(FlxEase))
				if (f.toLowerCase() == n) return Reflect.field(FlxEase, f);
		}
		return null;
	}

	static function tween(tag:String, target:Dynamic, values:Dynamic, time:Float, e:String) {
		if (tweens.exists(tag)) tweens.get(tag).cancel();
		if (target == null) return;
		tweens.set(tag, FlxTween.tween(target, values, time, {
			ease: ease(e),
			onComplete: (_) -> {
				tweens.remove(tag);
				PsychLuaScript.callAll("onTweenCompleted", [tag]);
			}
		}));
	}

	static function addSprite(tag:String, s:FlxSprite) {
		var old:Dynamic = PsychProps.objects.get(tag);
		if (old != null) {
			PsychProps.game.remove(old, true);
			old.destroy();
		}
		s.antialiasing = true;
		PsychProps.objects.set(tag, s);
	}

	static var animPrefix:Map<String, String> = new Map();
	static var videoMake:Dynamic;
	static var videoPlay:Dynamic;

	static function shaderOf(tag:String):FunkinShader {
		var o:Dynamic = obj(tag);
		if (o == null) return null;
		var sh:Dynamic = o.shader;
		return (sh is FunkinShader) ? cast sh : null;
	}

	static function uniform(tag:String, name:String, value:Dynamic) {
		PsychProps.ownShader(tag, obj(tag));
		var s = shaderOf(tag);
		if (s != null) s.hset(name, value);
	}

	static function haxeCode(code:String):Dynamic {
		if (code.indexOf("Main.fpsVar") >= 0) return null; // el contador de FPS de Psych no existe aqui
		code = ~/game\.(boyfriend|dad|gf)\.healthColorArray/g.replace(code, "healthColor(\"$1\")");
		if (code.indexOf("VideoHandler") >= 0) return null; // el video del mod lo maneja el evento/API propia
		var script = PsychLuaScript.running;
		if (script.hs == null) {
			var h:HScript = cast Script.fromString("", script.fileName + ".hx");
			h.load();
			h.set("game", new PsychProps.PsychGame());
			h.set("getVar", (k:String) -> PsychProps.vars.get(k));
			h.set("healthColor", function(n:String):Array<Int> {
				var c:Dynamic = PsychProps.object(n);
				var col:flixel.util.FlxColor = (c != null && c.iconColor != null) ? c.iconColor : 0xFFA1A1A1;
				return [col.red, col.green, col.blue];
			});
			h.set("setVar", (k:String, v:Dynamic) -> PsychProps.vars.set(k, v));
			h.set("ShaderFilter", openfl.filters.ShaderFilter);
			h.set("cameraSpeed", 1.0);
			h.set("playbackRate", 1.0);
			h.set("createGlobalCallback", function(n:String, f:Dynamic) {});
			h.set("parentLua", {call: function(n:String, a:Array<Dynamic>):Dynamic return null});
			script.hs = h;
		}
		var h = script.hs;
		h.loadFromString(code);
		@:privateAccess
		return h.interp.exprReturn(h.expr);
	}

	public static function register(l:State) {
		inline function add(n:String, f:Dynamic) Lua_helper.add_callback(l, n, f);
		var game = () -> PsychProps.game;

		// variables compartidas entre scripts (game.variables de Psych)
		add("setVar", (k:String, v:Dynamic) -> { PsychProps.vars.set(k, v); return v; });
		add("getVar", (k:String) -> PsychProps.vars.get(k));

		// propiedades
		add("getProperty", (p:String) -> PsychProps.get(p));
		add("setProperty", (p:String, v:Dynamic) -> PsychProps.set(p, v));
		add("getPropertyFromGroup", function(g:String, i:Int, f:String):Dynamic {
			var o:Dynamic = PsychProps.group(g)[i];
			if (o == null) return null;
			if (o is PsychProps.VNote) return (o : PsychProps.VNote).get(f);
			for (part in f.split(".")) o = (o is funkin.game.Note) ? PsychProps.noteProp(o, part) : ((o is PsychProps.VNote) ? o.get(part) : Reflect.getProperty(o, part));
			return o;
		});
		add("setPropertyFromGroup", function(g:String, i:Int, f:String, v:Dynamic) {
			var o:Dynamic = PsychProps.group(g)[i];
			if (o is PsychProps.VNote) { (o : PsychProps.VNote).set(f, v); return; }
			var parts = f.split(".");
			var last = parts.pop();
			for (part in parts) if (o != null) o = Reflect.getProperty(o, part);
			PsychProps.setField(o, last, v);
		});
		add("getPropertyFromClass", function(c:String, f:String):Dynamic {
			if (c.endsWith("ClientPrefs")) return f == "downScroll" ? PsychProps.game.downscroll : true;
			if (c.endsWith("Conductor")) return Reflect.getProperty(funkin.backend.system.Conductor, f);
			if (f == "SONG.notes") return [{mustHitSection: false}];
			if (c == "Main" && f.indexOf("fpsVar") == 0) return f.endsWith("currentFPS") ? Math.round(1 / Math.max(FlxG.elapsed, 0.0001)) : null;
			return PsychProps.classProp(c, f);
		});
		add("setPropertyFromClass", function(c:String, f:String, v:Dynamic) {});
		add("getObjectOrder", (t:String) -> game().members.indexOf(obj(t)));
		add("setObjectOrder", function(t:String, i:Int) {
			var o:Dynamic = obj(t);
			if (o == null) return;
			game().remove(o, true);
			game().insert(i, o);
		});

		// sprites
		add("makeLuaSprite", function(tag:String, ?img:String, ?x:Float, ?y:Float) {
			var s = new funkin.backend.psych.PsychLuaSprite(x == null ? 0 : x, y == null ? 0 : y);
			if (img != null && img != "") s.loadGraphic(Paths.image(img));
			else s.makeGraphic(1, 1, 0x00000000);
			addSprite(tag, s);
		});
		add("makeAnimatedLuaSprite", function(tag:String, img:String, ?x:Float, ?y:Float) {
			var s = new funkin.backend.psych.PsychLuaSprite(x == null ? 0 : x, y == null ? 0 : y);
			s.frames = Paths.getFrames(img);
			addSprite(tag, s);
		});
		add("makeGraphic", function(tag:String, w:Int, h:Int, c:String) {
			var s:FlxSprite = obj(tag);
			if (s != null) s.makeGraphic(w, h, color(c));
		});
		add("loadGraphic", function(tag:String, img:String) {
			var s:FlxSprite = obj(tag);
			if (s != null) s.loadGraphic(Paths.image(img));
		});
		add("addAnimationByPrefix", function(tag:String, anim:String, prefix:String, ?fps:Float, ?loop:Bool) {
			var s:FlxSprite = obj(tag);
			if (s == null || s.frames == null || prefix == null || prefix == "") return;
			var key = tag + "|" + anim;
			if (s.animation.exists(anim) && animPrefix.get(key) == prefix) return; // Psych lo vuelve a agregar en cada cuadro
			if (s.animation.exists(anim)) s.animation.remove(anim);
			animPrefix.set(key, prefix);
			s.animation.addByPrefix(anim, prefix, fps == null ? 24 : fps, loop != false);
			if (s.animation.curAnim == null && s.animation.exists(anim)) s.animation.play(anim);
		});
		add("addAnimationByIndices", function(tag:String, anim:String, prefix:String, indices:Dynamic, ?fps:Float, ?loop:Bool) {
			var s:FlxSprite = obj(tag);
			if (s == null || s.frames == null) return;
			var idx:Array<Int> = [];
			if (indices is String) { for (x in (indices : String).split(",")) { var n = Std.parseInt(StringTools.trim(x)); if (n != null) idx.push(n); } }
			else if (indices is Array) idx = [for (x in (indices : Array<Dynamic>)) Std.int(x)];
			s.animation.addByIndices(anim, prefix, idx, "", fps == null ? 24 : fps, loop == true);
		});
		var play = function(tag:String, anim:String, ?forced:Bool) {
			var s:Dynamic = obj(tag);
			if (s == null) return;
			if (s is funkin.game.Character) s.playAnim(anim, forced == true);
			else if (s.animation != null && s.animation.exists(anim)) s.animation.play(anim, forced == true);
		};
		add("objectPlayAnimation", play);
		// alias de Psych viejo
		add("luaSpritePlayAnimation", play);
		add("luaSpriteAddAnimationByPrefix", function(tag:String, anim:String, prefix:String, ?fps:Float, ?loop:Bool) {
			var s:FlxSprite = obj(tag);
			if (s == null || s.frames == null || prefix == null || prefix == "") return;
			if (s.animation.exists(anim)) s.animation.remove(anim);
			s.animation.addByPrefix(anim, prefix, fps == null ? 24 : fps, loop != false);
			if (s.animation.curAnim == null && s.animation.exists(anim)) s.animation.play(anim);
		});
		add("luaSpriteAddAnimation", function(tag:String, anim:String, frames:Dynamic, ?fps:Float, ?loop:Bool) {
			var s:FlxSprite = obj(tag);
			if (s == null) return;
			var idx:Array<Int> = [];
			if (frames is Array) idx = [for (x in (frames : Array<Dynamic>)) Std.int(x)];
			s.animation.add(anim, idx, fps == null ? 24 : fps, loop != false);
		});
		var byIdx = function(tag:String, anim:String, prefix:String, indices:Dynamic, ?fps:Float, ?loop:Bool) {
			var s:FlxSprite = obj(tag);
			if (s == null || s.frames == null) return;
			var idx:Array<Int> = [];
			if (indices is String) { for (x in (indices : String).split(",")) { var n = Std.parseInt(StringTools.trim(x)); if (n != null) idx.push(n); } }
			else if (indices is Array) idx = [for (x in (indices : Array<Dynamic>)) Std.int(x)];
			s.animation.addByIndices(anim, prefix, idx, "", fps == null ? 24 : fps, loop == true);
		};
		add("luaSpriteAddAnimationByIndices", byIdx);
		add("luaSpriteAddAnimationByIndicesLoop", function(tag:String, anim:String, prefix:String, indices:Dynamic, ?fps:Float) byIdx(tag, anim, prefix, indices, fps, true));
		add("setPropertyLuaSprite", function(tag:String, f:String, v:Dynamic) PsychProps.set(tag + "." + f, v));
		add("getHealth", () -> game().health);
		add("playAnim", play);
		add("addOffset", function(tag:String, anim:String, x:Float, y:Float) {
			var s:Dynamic = obj(tag);
			if (s is funkin.game.Character) s.addOffset(anim, x, y);
		});
		add("addLuaSprite", function(tag:String, ?front:Bool) {
			var s:Dynamic = obj(tag);
			if (s != null) PsychProps.insertSprite(s, front == true);
		});
		add("removeLuaSprite", function(tag:String, ?destroy:Bool) {
			var s:Dynamic = obj(tag);
			if (s == null) return;
			game().remove(s, true);
			if (destroy != false) {
				s.destroy();
				PsychProps.objects.remove(tag);
			}
		});
		add("scaleObject", function(tag:String, x:Float, y:Float, ?upd:Bool) {
			var s:FlxSprite = obj(tag);
			if (s == null) return;
			s.scale.set(x, y);
			if (upd != false) s.updateHitbox();
		});
		add("setScrollFactor", function(tag:String, x:Float, y:Float) {
			var s:FlxSprite = obj(tag);
			if (s != null) s.scrollFactor.set(x, y);
		});
		add("setLuaSpriteScrollFactor", function(tag:String, x:Float, y:Float) {
			var s:FlxSprite = obj(tag);
			if (s != null) s.scrollFactor.set(x, y);
		});
		add("setObjectCamera", function(tag:String, cam:String) {
			var s:FlxSprite = obj(tag);
			if (s != null) s.cameras = [PsychProps.camera(cam)];
		});
		add("setBlendMode", function(tag:String, mode:String) {
			var s:FlxSprite = obj(tag);
			if (s != null) s.blend = (mode.toLowerCase() : openfl.display.BlendMode);
		});
		add("precacheImage", function(k:String) { Paths.image(k); });
		add("checkFileExists", function(f:String, ?absolute:Bool):Bool {
			if (f == null) return false;
			if (openfl.utils.Assets.exists("assets/" + f)) return true;
			if (openfl.utils.Assets.exists(f)) return true;
			// las ids de Psych "images/x.png" -> Codename; se prueba tambien con la ruta de Paths
			try { if (Paths.getPath(f) != null && openfl.utils.Assets.exists(Paths.getPath(f))) return true; } catch (e) {}
			return false;
		});
		add("cameraSetTarget", function(who:String) {
			var o:Dynamic = PsychProps.get(who == "dad" ? "dad" : who);
			var g = game();
			if (o == null || g == null || g.camFollow == null) return;
			PsychProps.camTaken = true;
			if (o is funkin.game.Character) {
				var pt = cast(o, funkin.game.Character).getCameraPosition();
				g.camFollow.setPosition(pt.x, pt.y);
				pt.put();
			}
		});
		add("getColorFromHex", (c:String) -> (color(c) : Int));

		// textos
		add("makeLuaText", function(tag:String, text:String, w:Float, x:Float, y:Float) {
			var t = new funkin.backend.psych.PsychLuaText(x, y, w, text, 16);
			t.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
			t.cameras = [game().camHUD];
			addSprite(tag, t);
			texts.set(tag, t);
		});
		add("addLuaText", function(tag:String) { if (texts.exists(tag)) game().add(texts.get(tag)); });
		add("setTextString", function(tag:String, v:String) { if (texts.exists(tag)) texts.get(tag).text = v; });
		add("getTextString", function(tag:String):String return texts.exists(tag) ? texts.get(tag).text : "");
		add("getTextSize", function(tag:String):Int return texts.exists(tag) ? texts.get(tag).size : 0);
		add("setTextItalic", function(tag:String, v:Bool) {});
		add("callOnScripts", (f:String, ?a:Array<Dynamic>) -> PsychLuaScript.callAll(f, a));
		add("setTextSize", function(tag:String, v:Int) { if (texts.exists(tag)) texts.get(tag).size = v; });
		add("setTextFont", function(tag:String, v:String) { if (texts.exists(tag)) texts.get(tag).font = Paths.getPath('fonts/$v'); });
		add("setTextColor", function(tag:String, v:String) { if (texts.exists(tag)) texts.get(tag).color = color(v); });
		add("setTextBorder", function(tag:String, size:Float, c:String) {
			var t = texts.get(tag);
			if (t == null) return;
			t.borderSize = size;
			t.borderColor = color(c);
		});
		add("setTextAlignment", function(tag:String, v:String) { if (texts.exists(tag)) texts.get(tag).alignment = cast v.toLowerCase(); });

		// tweens y timers
		add("doTweenX", (t:String, o:String, v:Float, d:Float, ?e:String) -> tween(t, obj(o), {x: v}, d, e));
		add("doTweenY", (t:String, o:String, v:Float, d:Float, ?e:String) -> tween(t, obj(o), {y: v}, d, e));
		add("doTweenAlpha", (t:String, o:String, v:Float, d:Float, ?e:String) -> tween(t, obj(o), {alpha: v}, d, e));
		add("doTweenAngle", (t:String, o:String, v:Float, d:Float, ?e:String) -> tween(t, obj(o), {angle: v}, d, e));
		add("doTweenZoom", (t:String, o:String, v:Float, d:Float, ?e:String) -> tween(t, PsychProps.camera(o), {zoom: v}, d, e));
		add("doTweenColor", function(t:String, o:String, c:String, d:Float, ?e:String) {
			var s:FlxSprite = obj(o);
			if (s != null) FlxTween.color(s, d, s.color, color(c), {ease: ease(e), onComplete: (_) -> PsychLuaScript.callAll("onTweenCompleted", [t])});
		});
		add("noteTweenX", (t:String, i:Dynamic, v:Float, d:Float, ?e:String) -> tween(t, PsychProps.group("strumLineNotes")[Std.parseInt(Std.string(i))], {x: v}, d, e));
		add("noteTweenAngle", (t:String, i:Dynamic, v:Float, d:Float, ?e:String) -> tween(t, PsychProps.group("strumLineNotes")[Std.parseInt(Std.string(i))], {angle: v}, d, e));
		add("noteTweenDirection", (t:String, i:Dynamic, v:Float, d:Float, ?e:String) -> tween(t, PsychProps.group("strumLineNotes")[Std.parseInt(Std.string(i))], {direction: v}, d, e));
		add("noteTweenY", (t:String, i:Dynamic, v:Float, d:Float, ?e:String) -> tween(t, PsychProps.group("strumLineNotes")[Std.parseInt(Std.string(i))], {y: v}, d, e));
		add("noteTweenAlpha", (t:String, i:Dynamic, v:Float, d:Float, ?e:String) -> tween(t, PsychProps.group("strumLineNotes")[Std.parseInt(Std.string(i))], {alpha: v}, d, e));
		add("cancelTween", function(t:String) { if (tweens.exists(t)) tweens.get(t).cancel(); });
		add("runTimer", function(tag:String, ?time:Float, ?loops:Int) {
			if (timers.exists(tag)) timers.get(tag).cancel();
			timers.set(tag, new FlxTimer().start(time == null ? 1 : time,
				(tmr) -> PsychLuaScript.callAll("onTimerCompleted", [tag, tmr.elapsedLoops, tmr.loopsLeft]), loops == null ? 1 : loops));
		});
		add("cancelTimer", function(t:String) { if (timers.exists(t)) timers.get(t).cancel(); });

		add("callScript", function(path:String, f:String, ?args:Dynamic):Dynamic {
			var want = path.toLowerCase().replace("\\", "/");
			if (want.endsWith(".lua")) want = want.substr(0, want.length - 4);
			// VideoSpriteHandler.lua usa MP4Handler (vlc viejo): se atiende con el reproductor nativo
			if (want.endsWith("videospritehandler") && f == "makeVideoSprite" && videoMake != null && (args is Array)) {
				var a:Array<Dynamic> = cast args;
				videoMake(a[0], a[2] == null ? 0 : a[2], a[3] == null ? 0 : a[3], a[4]);
				videoPlay(a[0], a[1], false);
				return null;
			}
			for (s in PsychLuaScript.all) {
				var have = Std.string(s.path).toLowerCase().replace("\\", "/");
				if (have.endsWith(".lua")) have = have.substr(0, have.length - 4);
				if (have == want || have.endsWith("/" + want)) {
					s.lcall(f, (args is Array) ? cast args : null);
					return null;
				}
			}
			return null;
		});
		// shaders
		add("initLuaShader", (n:String, ?v:Int) -> true);
		add("setSpriteShader", function(tag:String, n:String) {
			var s:FlxSprite = obj(tag);
			if (s == null) return;
			if (n == null || n == "") { s.shader = null; return; }
			// una instancia por objeto+nombre (los uniforms son por objeto), y se reutiliza
			var sh = PsychProps.shaderFor(n);
			if (sh != null) { s.shader = sh; PsychProps.sharedTags.set(tag, n); }
		});
		add("removeSpriteShader", function(tag:String) {
			var s:FlxSprite = obj(tag);
			if (s != null) s.shader = null;
		});
		add("setShaderFloat", (t:String, n:String, v:Float) -> uniform(t, n, v));
		add("setShaderFloatArray", (t:String, n:String, v:Dynamic) -> uniform(t, n, v));
		add("setShaderInt", (t:String, n:String, v:Int) -> uniform(t, n, v));

		// varios
		add("getRandomInt", (a:Int, b:Int) -> FlxG.random.int(a, b));
		add("getRandomFloat", (a:Float, b:Float) -> FlxG.random.float(a, b));
		add("getRandomBool", (?c:Float) -> FlxG.random.bool(c == null ? 50 : c));
		var sounds:Map<String, flixel.sound.FlxSound> = new Map();
		add("playSound", function(n:String, ?v:Float, ?tag:String, ?loop:Bool) {
			var snd = FlxG.sound.play(Paths.sound(n), v == null ? 1 : v, loop == true);
			if (tag != null && tag != "") sounds.set(tag, snd);
		});
		add("stopSound", function(tag:String) { var sn = sounds.get(tag); if (sn != null) { sn.stop(); sounds.remove(tag); } });
		add("soundFadeOut", function(tag:String, ?dur:Float, ?to:Float) { var sn = sounds.get(tag); if (sn != null) sn.fadeOut(dur == null ? 1 : dur, to == null ? 0 : to); });
		add("soundFadeIn", function(tag:String, ?dur:Float, ?from:Float, ?to:Float) { var sn = sounds.get(tag); if (sn != null) sn.fadeIn(dur == null ? 1 : dur, from == null ? 0 : from, to == null ? 1 : to); });
		add("precacheSound", function(n:String) {});
		add("luaSpriteExists", (tag:String) -> PsychProps.objects.exists(tag));
		add("luaTextExists", (tag:String) -> PsychProps.objects.exists(tag));
		add("luaSoundExists", (tag:String) -> sounds.exists(tag));
		add("getMidpointX", function(tag:String):Float { var o:Dynamic = PsychProps.object(tag); if (o == null) return 0; var m = o.getMidpoint(); var r = m.x; m.put(); if (Std.isOfType(o, funkin.game.Character)) { var ch = cast(o, funkin.game.Character); r += ch.globalOffset.x; if (ch.__psy && ch.defaultScale != 1) r += ch.width * (ch.defaultScale - 1) / 2; } return r; });
		add("getMidpointY", function(tag:String):Float { var o:Dynamic = PsychProps.object(tag); if (o == null) return 0; var m = o.getMidpoint(); var r = m.y; m.put(); if (Std.isOfType(o, funkin.game.Character)) { var ch = cast(o, funkin.game.Character); r += ch.globalOffset.y; if (ch.__psy && ch.defaultScale != 1) r += ch.height * (ch.defaultScale - 1) / 2; } return r; });
		add("getGraphicMidpointX", function(tag:String):Float { var o:Dynamic = PsychProps.object(tag); if (o == null) return 0; var m = o.getGraphicMidpoint(); var r = m.x; m.put(); return r; });
		add("getGraphicMidpointY", function(tag:String):Float { var o:Dynamic = PsychProps.object(tag); if (o == null) return 0; var m = o.getGraphicMidpoint(); var r = m.y; m.put(); return r; });
		add("screenCenter", function(tag:String, ?axes:String) {
			var o:Dynamic = PsychProps.object(tag);
			if (o == null) return;
			var a = axes == null ? "xy" : axes.toLowerCase();
			if (a.indexOf("x") >= 0) o.x = (1280 - o.width) / 2;
			if (a.indexOf("y") >= 0) o.y = (FlxG.height - o.height) / 2;
		});
		add("characterPlayAnim", function(who:String, anim:String, ?force:Bool) {
			var o:Dynamic = PsychProps.object(who);
			if (o != null && o.playAnim != null) { o.playAnim(anim, force == true); PsychProps.animCalled = true; }
		});
		add("startCountdown", () -> PsychLuaScript.doStartCountdown());
		add("addLuaScript", function(path:String, ?ignoreAlreadyRunning:Bool):Void {
			var base = path.endsWith(".lua") ? path : path + ".lua";
			for (sc in PsychLuaScript.all) if (sc.path != null && sc.path.endsWith(base)) return;
			var full = Paths.file(base);
			if (!openfl.utils.Assets.exists(full)) { Logs.warn("[Psych] addLuaScript: no existe " + base); return; }
			PsychProps.game.scripts.add(new PsychLuaScript(full));
		});
		add("runHaxeFunction", function(fn:String, ?args:Array<Dynamic>):Dynamic {
			var script = PsychLuaScript.running;
			if (script == null || script.hs == null) return null;
			var f:Dynamic = @:privateAccess script.hs.interp.variables.get(fn);
			return f == null ? null : Reflect.callMethod(null, f, args == null ? [] : args);
		});
		add("callMethod", function(path:String, ?args:Array<Dynamic>):Dynamic {
			var i = path.lastIndexOf(".");
			if (i < 0) return null;
			var o:Dynamic = PsychProps.get(path.substr(0, i));
			var f:Dynamic = o == null ? null : Reflect.getProperty(o, path.substr(i + 1));
			return f == null ? null : Reflect.callMethod(o, f, args == null ? [] : args);
		});
		add("callMethodFromClass", function(cls:String, fn:String, ?args:Array<Dynamic>):Dynamic {
			if (cls.endsWith("Paths") && fn == "video") return Paths.file("videos/" + (args == null ? "" : Std.string(args[0])) + ".mp4");
			var c = Type.resolveClass(cls.startsWith("backend.") ? "funkin." + cls : cls);
			if (c == null) return null;
			var f:Dynamic = Reflect.field(c, fn);
			return f == null ? null : Reflect.callMethod(c, f, args == null ? [] : args);
		});
		add("getSongPosition", () -> funkin.backend.system.Conductor.songPosition);
		add("keyboardJustPressed", (k:String) -> Reflect.getProperty(FlxG.keys.justPressed, k.toUpperCase()));
		add("keyboardPressed", (k:String) -> Reflect.getProperty(FlxG.keys.pressed, k.toUpperCase()));
		add("keyboardReleased", (k:String) -> Reflect.getProperty(FlxG.keys.justReleased, k.toUpperCase()));
		add("addHealth", function(v:Float) { var g = game(); g.health += v; });
		add("getShaderFloat", function(tag:String, n:String):Dynamic { var sh = shaderOf(tag); return sh == null ? null : sh.hget(n); });
		add("stringSplit", (s:String, sep:String) -> s.split(sep));
		add("stringStartsWith", (s:String, p:String) -> StringTools.startsWith(s, p));
		add("stringEndsWith", (s:String, p:String) -> StringTools.endsWith(s, p));
		add("stringTrim", (s:String) -> StringTools.trim(s));
		add("setGraphicSize", function(tag:String, x:Float, ?y:Float, ?upd:Bool) {
			var o:Dynamic = PsychProps.object(tag);
			if (o == null) return;
			o.setGraphicSize(x, y == null ? 0 : y);
			if (upd != false) o.updateHitbox();
		});
		add("updateHitbox", function(tag:String) { var o:Dynamic = PsychProps.object(tag); if (o != null) o.updateHitbox(); });
		// raton / toque (en coordenadas de 1280 para los mods de Psych)
		add("getMouseX", function(cam:String):Float {
			var c = PsychProps.camera(cam);
			var x = FlxG.mouse.getScreenPosition(c).x;
			return PsychShift.hudCamName(cam) ? x - PsychShift.offset() : x;
		});
		add("getMouseY", function(cam:String):Float return FlxG.mouse.getScreenPosition(PsychProps.camera(cam)).y);
		add("mousePressed", (?b:String) -> b == "right" ? FlxG.mouse.pressedRight : FlxG.mouse.pressed);
		add("mouseClicked", (?b:String) -> b == "right" ? FlxG.mouse.justPressedRight : FlxG.mouse.justPressed);
		add("mouseReleased", (?b:String) -> b == "right" ? FlxG.mouse.justReleasedRight : FlxG.mouse.justReleased);
		var keyOf = function(k:String, mode:Int):Bool {
			var g = game();
			var c = g.controls;
			var kk = k.toLowerCase();
			switch (kk) {
				case "left": return mode == 0 ? c.LEFT_P : mode == 1 ? c.LEFT : c.LEFT_R;
				case "down": return mode == 0 ? c.DOWN_P : mode == 1 ? c.DOWN : c.DOWN_R;
				case "up": return mode == 0 ? c.UP_P : mode == 1 ? c.UP : c.UP_R;
				case "right": return mode == 0 ? c.RIGHT_P : mode == 1 ? c.RIGHT : c.RIGHT_R;
				case "accept": return c.ACCEPT;
			}
			var f = Reflect.getProperty(mode == 0 ? FlxG.keys.justPressed : mode == 1 ? FlxG.keys.pressed : FlxG.keys.justReleased, k.toUpperCase());
			return f == true;
		};
		add("keyJustPressed", (k:String) -> keyOf(k, 0));
		add("keyPressed", (k:String) -> keyOf(k, 1));
		add("keyReleased", (k:String) -> keyOf(k, 2));
		add("cameraShake", (c:String, i:Float, d:Float) -> PsychProps.camera(c).shake(i, d));
		add("cameraFlash", (c:String, col:String, d:Float, ?force:Bool) -> PsychProps.camera(c).flash(color(col), d, null, force == true));
		add("triggerEvent", function(n:String, ?a:String, ?b:String) {
			PsychProps.game.executeEvent({name: "Psych Event", time: funkin.backend.system.Conductor.songPosition, params: [n, a, b]});
		});
		add("setOnLuas", (k:String, v:Dynamic) -> PsychLuaScript.setAll(k, v));
		add("callOnLuas", (f:String, ?a:Array<Dynamic>) -> PsychLuaScript.callAll(f, a));
		add("debugPrint", (?a:Dynamic, ?b:Dynamic, ?c:Dynamic) -> Logs.trace('[Lua] $a ${b == null ? "" : b} ${c == null ? "" : c}'));
		add("close", function() { PsychLuaScript.running.active = false; });
		add("endSong", () -> PsychProps.game.endSong());
		add("addHaxeLibrary", function(n:String, ?pack:String) {});
		add("runHaxeCode", (code:String) -> haxeCode(code));
		// ---- video (hxvlc, via el VSVideoSprite del motor) ----
		#if VIDEO_CUTSCENES
		var vids:Map<String, funkin.backend.vslice.api.VSVideo.VSVideoSprite> = new Map();
		// fondo negro detras de cada video (para que no se vea lo de atras sin estirar el video)
		var bgs:Map<String, FlxSprite> = new Map();
		var dropBg = function(tag:String) {
			var b = bgs.get(tag);
			if (b == null) return;
			PsychProps.game.remove(b, true);
			b.destroy();
			bgs.remove(tag);
		};
		// el video se queda en su tamano original (sin agrandar ni estirar), centrado
		var fit = function(s:funkin.backend.vslice.api.VSVideo.VSVideoSprite) {
			// llena de arriba a abajo manteniendo la proporcion (los lados quedan negros, sin estirar)
			s.scale.set(1, 1);
			s.updateHitbox();
			if (s.height > 0) {
				var k = FlxG.height / s.height;
				s.scale.set(k, k);
				s.updateHitbox();
			}
			s.setPosition((FlxG.width - s.width) / 2, (FlxG.height - s.height) / 2);
		};
		var mk = function(tag:String, x:Float, y:Float, cam:String):Bool {
			var old = vids.get(tag);
			if (old != null) { PsychProps.game.remove(old, true); old.destroy(); }
			dropBg(tag);
			var s = new funkin.backend.vslice.api.VSVideo.VSVideoSprite(x, y);
			// en la camara de arriba del todo (como el video de Psych, que va sobre toda la pantalla)
			s.cameras = [PsychProps.camOther];
			var bg = new FlxSprite(0, 0).makeGraphic(1, 1, 0xFF000000);
			bg.setGraphicSize(FlxG.width, FlxG.height);
			bg.updateHitbox();
			bg.scrollFactor.set();
			bg.cameras = [PsychProps.camOther];
			bgs.set(tag, bg);
			vids.set(tag, s);
			PsychProps.objects.set(tag, s);
			PsychProps.insertSprite(bg, false);
			PsychProps.insertSprite(s, false);
			return true;
		};
		var pl = function(tag:String, file:String, ?loop:Bool, ?onDone:Void->Void):Bool {
			var s = vids.get(tag);
			if (s == null) { mk(tag, 0, 0, "camHUD"); s = vids.get(tag); }
			if (file == null) return false;
			var f = file.indexOf(".") >= 0 ? file : file + ".mp4";
			var ok = false;
			s.bitmap.onFormatSetup.add(function() fit(s));
			s.bitmap.onEndReached.add(function() {
				PsychLuaScript.callAll("onVideoEnded", [tag]);
				PsychLuaScript.callAll("onVideoFinished", [tag]);
				if (loop == true) return;
				// al terminar el video se quita, como hace el MP4Handler de Psych
				new flixel.util.FlxTimer().start(0.05, function(_) {
					if (vids.get(tag) != s) return;
					PsychProps.game.remove(s, true);
					dropBg(tag);
					s.visible = false;
					vids.remove(tag);
					PsychProps.objects.remove(tag);
					try s.destroy() catch (e) {}
					if (onDone != null) onDone();
				});
			});
			try ok = s.load("assets/videos/" + f, loop == true ? ["input-repeat=65535"] : []) catch (e) {}
			if (ok) ok = s.play();
			if (ok) new flixel.util.FlxTimer().start(1, function(tm) {
				if (vids.get(tag) != s) { tm.cancel(); return; }
				var t:Dynamic = null;
				try t = Reflect.getProperty(s.bitmap, "time") catch (e) {}
				trace("[Psych][Video] " + tag + " t=" + t + " vis=" + s.visible + " a=" + s.alpha + " pos=" + s.x + "," + s.y + " size=" + s.width + "x" + s.height + " idx=" + PsychProps.game.members.indexOf(s) + "/" + PsychProps.game.members.length);
			}, 0);
			return ok;
		};
		videoMake = mk; videoPlay = pl;
		add("makeVideoSprite", mk);
		add("playVideo", pl);
		add("startVideo", function(file:String, ?canSkip:Bool, ?forMidSong:Bool, ?loop:Bool, ?playOnLoad:Bool):Bool {
			// como PlayState.startVideo de Psych: el sprite queda como "videoCutscene" y, si no es a mitad de cancion,
			// al terminar se sigue con la cuenta regresiva (o con el final de la cancion)
			var tag = "videoCutscene";
			mk(tag, 0, 0, "camHUD");
			var sp = vids.get(tag);
			var finished = false;
			var skipper:Void->Void = null;
			var done = function() {
				if (finished) return;
				finished = true;
				if (skipper != null) FlxG.signals.postUpdate.remove(skipper);
				if (forMidSong != true) PsychLuaScript.resumeAfterVideo();
			};
			var ok = pl(tag, file, loop == true, done);
			if (!ok) return false;
			// tecla/boton Atras (Android) o Esc: saltar el video
			skipper = function() {
				if (finished || vids.get(tag) != sp) return;
				var back = false;
				#if android back = FlxG.android.justReleased.BACK || FlxG.android.justPressed.BACK; #end
				if (back || FlxG.keys.justPressed.ESCAPE) {
					PsychLuaScript.callAll("onVideoFinished", [tag]);
					try sp.stop() catch (e) {}
					PsychProps.game.remove(sp, true);
					dropBg(tag);
					sp.visible = false;
					vids.remove(tag);
					PsychProps.objects.remove(tag);
					try sp.destroy() catch (e) {}
					done();
				}
			};
			FlxG.signals.postUpdate.add(skipper);
			return true;
		});
		add("pausaVideo", function(tag:String) { var s = vids.get(tag); if (s != null) s.pause(); });
		add("reanudaVideo", function(tag:String) { var s = vids.get(tag); if (s != null) s.resume(); });
		add("liberarVideo", function(tag:String) {
			var s = vids.get(tag);
			if (s == null) return;
			PsychProps.game.remove(s, true);
			dropBg(tag);
			s.destroy();
			vids.remove(tag);
			PsychProps.objects.remove(tag);
		});
		#else
		add("makeVideoSprite", (tag:String, ?x:Float, ?y:Float, ?c:String) -> false);
		add("playVideo", (tag:String, f:String, ?l:Bool) -> false);
		add("startVideo", (f:String, ?s:Bool) -> false);
		#end
		add("precacheVideo", function(f:String) {});
		add("addCharacterToList", function(n:String, ?t:String) {});
		add("removeLuaScript", function(path:String, ?ignore:Bool):Bool {
			var want = path.toLowerCase().replace("\\", "/");
			if (want.endsWith(".lua")) want = want.substr(0, want.length - 4);
			for (s in PsychLuaScript.all.copy()) {
				var have = Std.string(s.path).toLowerCase().replace("\\", "/");
				if (have.endsWith(".lua")) have = have.substr(0, have.length - 4);
				if (have == want || have.endsWith("/" + want)) { s.active = false; return true; }
			}
			return false;
		});

	}
}
#end
