package funkin.backend.vslice;

import funkin.backend.vslice.api.*;
import funkin.backend.vslice.api.VSMisc;
import funkin.backend.vslice.api.VSVideo;
import funkin.backend.vslice.api.VSCutscenes;
import funkin.backend.vslice.api.VSBars;
import funkin.backend.vslice.api.VSTimeline;
import funkin.backend.vslice.api.VSStaticSprite;
import funkin.backend.vslice.api.VSDevice;
import funkin.backend.vslice.api.VSGlitchShader;
import funkin.backend.vslice.api.SongEvent.SongEventData;
import funkin.backend.vslice.api.VSPlayState.VSStage;
import hscript.Interp;

using StringTools;

/**
 * Resolves V-Slice class imports (`import funkin.modding.module.Module;`) found in `.hxc` scripts to their Codename look-alikes.
 */
class VSliceImports {
	public static var aliases:Map<String, Class<Dynamic>> = [
		"funkin.modding.module.Module" => Module,
		"funkin.play.event.SongEvent" => SongEvent,
		"funkin.data.song.SongData.SongEventData" => SongEventData,
		"funkin.play.notes.notekind.NoteKind" => NoteKind,
		"funkin.modding.events.ScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEvent.UpdateScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEvent.SongTimeScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEvent.NoteScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEvent.HitNoteScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEvent.SongEventScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEvent.CountdownScriptEvent" => ScriptEvent,
		"funkin.modding.events.ScriptEventDispatcher" => ScriptEvent,
		"funkin.play.PlayState" => VSPlayState,
		"funkin.Conductor" => VSConductor,
		"funkin.play.stage.Stage" => VSStage,
		"funkin.graphics.FunkinSprite" => VSFunkinSprite,
		"funkin.modding.module.ModuleHandler" => ModuleHandler,
		"funkin.modding.module.ScriptedModule" => Module,
		"funkin.play.event.ScriptedSongEvent" => SongEvent,
		"funkin.play.notes.notekind.ScriptedNoteKind" => NoteKind,
		"funkin.play.character.SparrowCharacter" => ScriptedCharacter,
		"funkin.play.character.MultiSparrowCharacter" => ScriptedCharacter,
		"funkin.play.character.PackerCharacter" => ScriptedCharacter,
		"funkin.play.character.AnimateAtlasCharacter" => ScriptedCharacter,
		"funkin.play.stage.ScriptedStage" => VSStage,
		"funkin.play.character.CharacterData.CharacterDataParser" => CharacterDataParser,
		"funkin.play.character.CharacterData.CharacterType" => CharacterType,
		"funkin.data.character.CharacterData.CharacterDataParser" => CharacterDataParser,
		"funkin.data.character.CharacterData.CharacterType" => CharacterType,
		"funkin.data.event.SongEventSchema" => SongEventSchema,
		"funkin.data.event.SongEventSchema.SongEventFieldType" => SongEventFieldType,
		"funkin.play.character.BaseCharacter" => BaseCharacter,
		"funkin.play.song.Song" => Song,
		"funkin.play.components.HealthIcon" => funkin.game.HealthIcon,
		"funkin.play.event.SongEventRegistry" => SongEventRegistry,
		"funkin.play.stage.StageProp" => StageProp,
		"funkin.modding.events.ScriptEvent.SongLoadScriptEvent" => ScriptEvent,
		"funkin.util.ReflectUtil" => ReflectUtil,
		"funkin.util.tools.FlxTweenUtil" => FlxTweenUtil,
		"funkin.util.FlxTweenUtil" => FlxTweenUtil,
		"funkin.save.Preferences" => Preferences,
		"funkin.ui.options.PreferencesMenu" => Preferences,
		"funkin.Preferences" => Preferences,
		"polymod.hscript._internal.PolymodScriptClass" => ReflectUtil,
		"funkin.modding.PolymodErrorHandler" => PolymodErrorHandler,
		"funkin.play.character.CharacterDataParser" => CharacterDataParser,
		"funkin.play.character.CharacterType" => CharacterType,
		"funkin.data.character.CharacterDataParser" => CharacterDataParser,
		"funkin.data.character.CharacterType" => CharacterType,
		"funkin.data.event.SongEventRegistry" => SongEventRegistry,
		"funkin.ui.options.OptionsState" => OptionsState,
		"funkin.modding.events.CountdownScriptEvent" => ScriptEvent,
		"funkin.modding.events.SongTimeScriptEvent" => ScriptEvent,
		"funkin.modding.events.NoteScriptEvent" => ScriptEvent,
		"funkin.modding.events.HitNoteScriptEvent" => ScriptEvent,
		"funkin.modding.events.UpdateScriptEvent" => ScriptEvent,
		"funkin.modding.events.SongEventScriptEvent" => ScriptEvent,
		"funkin.modding.events.SongLoadScriptEvent" => ScriptEvent,
		"funkin.save.Save" => Save,
		"funkin.data.notestyle.NoteStyleRegistry" => NoteStyleRegistry,
		"funkin.play.notes.notestyle.NoteStyle" => VSNoteStyle,
		"funkin.play.notes.Strumline" => Strumline,
		"funkin.play.notes.StrumlineNote" => StrumlineNote,
		"funkin.play.notes.NoteSprite" => NoteSprite,
		"funkin.Paths" => funkin.backend.assets.Paths,
		"funkin.assets.Paths" => funkin.backend.assets.Paths,
		"funkin.assets.Assets" => openfl.utils.Assets,
		"funkin.graphics.shaders.AdjustColorShader" => AdjustColorShader,
		"funkin.graphics.shaders.DropShadowShader" => DropShadowShader,
		"funkin.graphics.shaders.RuntimeRainShader" => RuntimeRainShader,
		"funkin.audio.FunkinSound" => VSFunkinSound,
		"funkin.FunkinMemory" => FunkinMemory,
		"funkin.data.song.SongRegistry" => VSRegistry,
		"funkin.data.stage.StageRegistry" => VSRegistry,
		"funkin.data.level.LevelRegistry" => VSRegistry,
		"funkin.data.player.PlayerRegistry" => VSRegistry,
		"funkin.data.dialogue.conversation.ConversationRegistry" => VSRegistry,
		"funkin.data.freeplay.album.AlbumRegistry" => VSRegistry,
		"funkin.data.freeplay.style.FreeplayStyleRegistry" => VSRegistry,
		"funkin.play.notes.notekind.NoteKindManager" => NoteKindManager,
		"funkin.util.MathUtil" => VSMathUtil,
		"funkin.util.Constants" => Constants,
		"funkin.util.SortUtil" => SortUtil,
		"funkin.util.EaseUtil" => EaseUtil,
		"funkin.play.scoring.Scoring" => Scoring,
		"funkin.input.Controls" => funkin.backend.system.Controls,
		"funkin.graphics.FunkinCamera" => flixel.FlxCamera,
		"funkin.ui.mainmenu.MainMenuState" => funkin.menus.MainMenuState,
		"funkin.ui.freeplay.FreeplayState" => funkin.menus.FreeplayState,
		"funkin.ui.title.TitleState" => funkin.menus.TitleState,
		"funkin.ui.story.StoryMenuState" => funkin.menus.StoryMenuState,
		"funkin.play.GameOverSubState" => funkin.game.GameOverSubstate,
		"funkin.ui.MusicBeatState" => funkin.backend.MusicBeatState,
		"funkin.ui.MusicBeatSubState" => funkin.backend.MusicBeatSubstate,
		"funkin.play.PlayStatePlaylist" => PlayStatePlaylist,
		"funkin.play.cutscene.VideoCutscene" => VSVideoCutscene,
		"funkin.graphics.video.FunkinVideoSprite" => VSVideoSprite,
		"funkin.ui.AtlasText" => VSAtlasText,
		"thx.Objects" => Objects,
		"funkin.Assets" => openfl.utils.Assets,
		"funkin.modding.events.SongRetryEvent" => ScriptEvent,
		"funkin.modding.events.PauseScriptEvent" => ScriptEvent,
		"funkin.modding.events.FocusScriptEvent" => ScriptEvent,
		"funkin.Highscore" => VSHighscore,
		"funkin.Constants" => Constants,
		"funkin.play.components.PopUpStuff" => VSStub,
		"funkin.play.notes.NoteSplash" => VSStub,
		"funkin.play.notes.NoteHoldCover" => VSStub,
		"funkin.util.HapticUtil" => VSHapticUtil,
		"funkin.util.HapticsMode" => VSHapticsMode,
		"funkin.data.character.CharacterRegistry" => VSCharacterRegistry,
		"funkin.util.Sequence" => Sequence,
		"funkin.play.Countdown" => VSCountdown,
		"air.CinematicBars" => VSCinematicBars,
		"air.StaticSprite" => VSStaticSprite,
		"air.shaders.GlitchShader" => VSGlitchShader,
		"funkin.util.SongSequence" => VSSongSequence,
		"funkin.tweens.FunkinTween" => VSFunkinTween,
		"funkin.play.cutscene.CutsceneQueue" => CutsceneQueue,
		"funkin.play.cutscene.type.CutsceneType" => CutsceneType,
		"flixel.group.FlxTypedSpriteGroup" => flixel.group.FlxSpriteGroup,
		"funkin.play.components.ComboMilestone" => VSStub,
		"funkin.play.components.ComboPopUp" => VSStub,
		"funkin.play.components.JudgementPopUp" => VSStub,
		"funkin.play.PauseSubState" => VSStub,
		"funkin.play.ResultState" => VSStub,
		"funkin.ui.debug.charting.ChartEditorState" => VSStub,
		"funkin.audio.SoundGroup" => VSStub,
		"funkin.api.discord.DiscordClient" => VSStub,
		"funkin.api.newgrounds.Medals" => VSStub,
		"funkin.api.newgrounds.NewgroundsClient" => VSStub,
		"funkin.util.WindowUtil" => VSStub,
		"funkin.util.FileUtil" => VSStub,
		"funkin.util.SerializerUtil" => VSStub,
		"funkin.util.PlatformUtil" => VSPlatformUtil,
		"funkin.play.cutscene.dialogue.Conversation" => VSStub,
		"funkin.play.cutscene.dialogue.ScriptedConversation" => VSStub,
		"funkin.graphics.adobeanimate.FlxAtlasSprite" => VSStub,
		"funkin.input.PreciseInputManager" => VSStub,
		"funkin.ui.transition.LoadingState" => VSStub,
		"funkin.play.notes.SustainTrail" => VSStub,
		"funkin.ui.freeplay.Album" => VSStub,
		"funkin.ui.freeplay.DJCharacter" => VSStub,
		"funkin.ui.freeplay.SongMenuItem" => VSStub,
		"funkin.ui.freeplay.FreeplayScore" => VSStub,
		"funkin.ui.freeplay.charselect.CharSelectSubState" => VSStub,
		"funkin.ui.transition.stickers.StickerSubState" => VSStub,
		"funkin.ui.FullScreenScaleMode" => VSStub,
		"funkin.audio.VoicesGroup" => VSStub,
		"funkin.audio.waveform.WaveformSprite" => VSStub,
		"funkin.audio.waveform.WaveformDataParser" => VSStub,
		"funkin.graphics.shaders.HSVShader" => VSStub,
		"funkin.graphics.shaders.GaussianBlurShader" => VSStub,
		"funkin.graphics.shaders.GrayscaleShader" => VSStub,
		"funkin.graphics.shaders.MosaicShader" => VSStub,
		"funkin.graphics.shaders.StrokeShader" => VSStub,
		"funkin.graphics.shaders.ColorSwapShader" => VSStub,
		"funkin.graphics.shaders.Grayscale" => VSStub,
		"funkin.play.cutscene.dialogue.DialogueBox" => VSStub,
		"funkin.play.cutscene.dialogue.SpeechBubble" => VSStub,
		"funkin.util.TimerUtil" => VSStub,
		"funkin.util.InputUtil" => VSStub,
		"funkin.util.VersionUtil" => VSStub,
		"funkin.util.GRhythm" => VSStub,
		"funkin.util.assets.FlxAnimationUtil" => VSStub,
		"funkin.util.assets.MapUtil" => VSStub,
		"funkin.util.assets.DataAssets" => VSStub,
		"funkin.util.assets.SoundUtil" => VSStub,
		"funkin.data.animation.AnimationData" => VSStub,
		"funkin.data.BaseRegistry" => VSStub,
		"funkin.data.IRegistryEntry" => VSStub,
		"funkin.play.GitarooPause" => VSStub,
		"funkin.play.components.SplashScreen" => VSStub,
		"funkin.ui.AlphabetText" => VSStub,
		"funkin.ui.freeplay.FreeplayStyle" => VSStub,
		"funkin.ui.story.Level" => VSStub,
		"funkin.ui.story.LevelTitle" => VSStub,
		"funkin.ui.story.LevelProp" => VSStub,
		"funkin.ui.mainmenu.MenuItem" => VSStub,
		"funkin.ui.credits.CreditsState" => VSStub,
		"funkin.ui.haxeui.HaxeUIState" => VSStub,
		"funkin.modding.base.ScriptedFlxRuntimeShader" => VSStub,
		"funkin.modding.base.ScriptedFunkinSprite" => VSStub,
		"funkin.modding.base.ScriptedMusicBeatState" => VSStub,
		"funkin.modding.base.ScriptedMusicBeatSubState" => VSStub,
		"funkin.modding.base.ScriptedFlxAtlasSprite" => VSStub,
		"funkin.util.macro.ConsoleMacro" => VSStub,
		"funkin.mobile.input.ControlsHandler" => VSStub,
		"funkin.mobile.util.InputUtil" => VSStub,
	];

	static var stubbed:Map<String, Bool> = [];

	/** Ultimo recurso: una clase importada que no existe se sustituye por `VSStub` para que el script cargue. */
	/** Reescribe usos de la API de V-Slice que no existen igual en Codename (`char.animOffsets[0]`, `char.globalOffsets[0]`). */
	public static function patchSource(code:String):String {
		if (code == null) return code;
		code = ~/([A-Za-z_][\w\.]*)\.animOffsets\[([01])\]/g.replace(code, "$1.__vsAnimOffset($2)");
		code = ~/[A-Za-z_][\w\.]*\.globalOffsets\[[01]\]/g.replace(code, "0");
		// V-Slice: Paths.videos("x") ; hxvlc no tiene volumeAdjust (0..1) sino volume (0..100)
		code = code.replace("Paths.videos(", "Paths.video(");
		// precache() solo abre el archivo; load() lo deja listo para que resume() lo reproduzca
		code = code.replace(".precache(Paths.video(", ".load(Paths.video(");
		// con los controles "Codename" los mods usan la distribucion de PC (flechas arriba)
		if (funkin.options.Options.controlStyle != "V-Slice") code = code.replace("#if mobile", "#if vslice_mobile_layout");
		code = addStageSetters(code);
		// opciones propias del mod A.I.R.: la clase vive en otro script y aqui no se comparte
		if (code.indexOf("class ReignitedOptions") < 0) {
			code = code.replace("ReignitedOptions.shadersEnabled()", "true");
			code = code.replace("ReignitedOptions.mechanicsEnabled()", "false");
		}
		// "fase" del personaje: sufijo para sus animaciones
		code = ~/([A-Za-z_][\w\.]*(\(\))?)\.currentPhase\s*=\s*([^;=]+);/g.replace(code, '$1.extra.set("vsSuffix", $3);');
		code = ~/\.bitmap\.volumeAdjust\s*=\s*([^;]+);/g.replace(code, ".bitmap.volume = ($1) * 100;");
		code = stripTypedefs(code);
		// zIndex: los sprites nativos no lo tienen -> VSZ
		code = ~/([A-Za-z_][\w\.]*)\.zIndex\s*=(?!=)\s*([^;]+);/g.replace(code, "VSZ.set($1, $2);");
		code = ~/([A-Za-z_][\w\.]*)\.zIndex\b(?!\s*=(?!=))/g.replace(code, "VSZ.get($1)");
		return code;
	}

	/** Un setter por cada `public var` de un stage, para que otros scripts puedan escribirla (ver VSStageRef). */
	static function addStageSetters(code:String):String {
		if (!~/extends\s+Stage\b/.match(code)) return code;
		var setters = "";
		var re = ~/public\s+var\s+(\w+)/;
		var rest = code;
		while (re.match(rest)) {
			var name = re.matched(1);
			setters += '\n\tpublic function __vsset_' + name + '(v) { ' + name + ' = v; return v; }';
			rest = re.matchedRight();
		}
		var end = code.lastIndexOf("}");
		return setters == "" || end < 0 ? code : code.substr(0, end) + setters + "\n" + code.substr(end);
	}

	/** hscript no parsea los `typedef X = { ... }` de V-Slice (solo son tipos): se quitan. */
	static function stripTypedefs(code:String):String {
		var re = ~/(^|\n)[ \t]*typedef\s+\w+\s*(<[^>]*>)?\s*=\s*\{/;
		var guard = 0;
		while (re.match(code) && guard++ < 50) {
			var start = re.matchedPos();
			var i = start.pos + start.len; // justo despues de la "{"
			var depth = 1;
			while (i < code.length && depth > 0) {
				var c = code.charAt(i);
				if (c == "{") depth++; else if (c == "}") depth--;
				i++;
			}
			while (i < code.length && (code.charAt(i) == " " || code.charAt(i) == ";")) i++;
			code = code.substr(0, start.pos) + "\n" + code.substr(i);
		}
		return code;
	}

	public static function stubImport(cl:Array<String>, ?asName:String, ?isWildcard:Bool, interp:Interp, ?script:String):Bool {
		if (isWildcard == true || cl == null || cl.length == 0) return false;
		var name = asName != null ? asName : cl[cl.length - 1];
		if (name == null || name.length == 0) return false;
		var full = cl.join(".");
		VSliceReport.missingImport(full, script);
		if (!stubbed.exists(full)) {
			stubbed.set(full, true);
			Logs.warn('[V-Slice] clase sin soporte "$full": se usa un stub (las llamadas a ella no haran nada)');
		}
		interp.variables.set(name, VSStub);
		return true;
	}

	/**
	 * @return Whether the import was handled.
	 */
	/**
	 * Codename ya trae variables predefinidas (PlayState, Conductor...) y hscript omite un `import` si el nombre ya existe,
	 * asi que los .hxc veian el PlayState de Codename y no el de V-Slice. Se quitan solo los nombres que el script importa.
	 */
	public static function releasePresets(code:String, interp:Interp):Void {
		interp.variables.set("VSZ", VSZ);
		var re = ~/import\s+([\w\.]+)(?:\s+as\s+(\w+))?\s*;/;
		var rest = code;
		while (re.match(rest)) {
			var full = re.matched(1);
			if (aliases.exists(full)) {
				var n = re.matched(2);
				if (n == null) n = full.substr(full.lastIndexOf(".") + 1);
				interp.variables.remove(n);
			}
			if (full == "flixel.FlxSprite" && re.matched(2) == null)
				interp.variables.set("FlxSprite", VSFunkinSprite); // los .hxc de V-Slice asumen `sprite.zIndex`
			rest = re.matchedRight();
		}
	}

	public static function tryImport(cl:Array<String>, ?asName:String, ?isWildcard:Bool, interp:Interp, ?script:String):Bool {
		if (isWildcard == true) {
			var pack = cl.filter(s -> s != "*").join(".") + ".";
			var found = false;
			for (key => cls in aliases) if (key.startsWith(pack) && key.substr(pack.length).indexOf(".") == -1) {
				interp.variables.set(key.substr(pack.length), cls);
				found = true;
			}
			return found;
		}

		var full = cl.join(".");
		var cls = aliases.get(full);
		if (cls == null) return false;
		if (cls == VSStub) VSliceReport.missingImport(full, script);
		interp.variables.set(asName != null ? asName : cl[cl.length - 1], cls);
		return true;
	}
}
