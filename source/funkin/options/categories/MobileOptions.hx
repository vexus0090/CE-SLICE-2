package funkin.options.categories;

import funkin.backend.utils.StorageUtil;

class MobileOptions extends TreeMenuScreen {
	/** V-Slice = modo Arrows + downscroll + hitbox invisible; Codename devuelve lo que tenias antes. */
	public static function applyControlStyle(value:String) {
		if (value == "V-Slice") {
			{
				Options.prevDownscroll = Options.downscroll;
				Options.prevHitboxMode = Options.hitboxMode == funkin.mobile.Hitbox.MODE_ARROWS ? "Four Lanes" : Options.hitboxMode;
				Options.prevInvisibleHitbox = Options.invisibleHitbox;
			}
			// el script VSliceMobile.hx coloca y agranda las flechas el solo: el modo Arrows del motor lo estorba
			Options.hitboxMode = funkin.mobile.Hitbox.MODE_LANES;
			Options.downscroll = true;
			Options.invisibleHitbox = true;
		} else {
			Options.hitboxMode = Options.prevHitboxMode;
			Options.downscroll = Options.prevDownscroll;
			Options.invisibleHitbox = Options.prevInvisibleHitbox;
		}
		Options.save();
	}

	public function new() {
		super('optionsTree.mobile-name', 'optionsTree.mobile-desc', 'MobileOptions.');

		add(new ArrayOption(getNameID('controlStyle'), getDescID('controlStyle'), ["Codename", "V-Slice"], ["Codename", "V-Slice"], 'controlStyle', (value:String) -> applyControlStyle(value)));
		add(new Checkbox(getNameID('touchDot'), getDescID('touchDot'), 'touchDot', () -> funkin.mobile.TouchDot.refresh()));
		add(new NumOption(getNameID('touchDotSize'), getDescID('touchDotSize'), 50, 400, 10, 'touchDotSize'));
		add(new ArrayOption(getNameID('hitboxMode'), getDescID('hitboxMode'), funkin.mobile.Hitbox.MODES, funkin.mobile.Hitbox.MODES, 'hitboxMode'));
		add(new Checkbox(getNameID('invisibleHitbox'), getDescID('invisibleHitbox'), 'invisibleHitbox'));
		add(new Checkbox(getNameID('invisiblePauseButton'), getDescID('invisiblePauseButton'), 'invisiblePauseButton'));
		add(new Checkbox(getNameID('haptics'), getDescID('haptics'), 'haptics', () -> funkin.mobile.Haptics.preview()));
		add(new NumOption(getNameID('hapticsIntensity'), getDescID('hapticsIntensity'), 0, 100, 10, 'hapticsIntensity', (_) -> funkin.mobile.Haptics.preview()));
		add(new ArrayOption(getNameID('screenStyle'), getDescID('screenStyle'), ["Original", "Full"], ["Original", "Full"], 'screenStyle', (_) -> funkin.backend.system.FunkinRatioScaleMode.refresh()));
		add(new Checkbox(getNameID('modMenusOriginal'), getDescID('modMenusOriginal'), 'modMenusOriginal', () -> funkin.backend.system.FunkinRatioScaleMode.refresh()));
		add(new Checkbox(getNameID('capHugeTextures'), getDescID('capHugeTextures'), 'capHugeTextures', () -> funkin.backend.utils.TextureCap.enabled = Options.capHugeTextures));

		#if android
		Options.storageType = StorageUtil.getStorageType();
		add(new ArrayOption(getNameID('storageType'), getDescID('storageType'), StorageUtil.STORAGE_TYPES, StorageUtil.STORAGE_TYPES, 'storageType', (value:String) -> {
			StorageUtil.setStorageType(value);
			if (StorageUtil.needsRestart())
				updateMenuDesc(TU.translate(getID('storageType-restart')));
		}));
		#end

		add(new ArrayOption(getNameID('hitboxColors'), getDescID('hitboxColors'), funkin.mobile.Hitbox.COLOR_MODES, funkin.mobile.Hitbox.COLOR_MODES, 'hitboxColors'));
		add(new Checkbox(getNameID('antiCrash'), getDescID('antiCrash'), 'antiCrash'));
		add(new TextOption(getNameID('storageInfo'), getDescID('storageInfo'), () -> {
			funkin.backend.system.modules.AntiCrash.showNotice('Storage', StorageUtil.getStorageInfo());
		}));
		add(new TextOption(getNameID('reextractAssets'), getDescID('reextractAssets'), () -> {
			StorageUtil.requestReextract();
			funkin.backend.system.modules.AntiCrash.showNotice('Assets will be extracted again', 'Restart the game to apply.');
		}));
		add(new TextOption(getNameID('resetModFiles'), getDescID('resetModFiles'), () -> {
			var count = funkin.backend.assets.ModGuard.getBlocked().length;
			funkin.backend.assets.ModGuard.clearBlocked();
			funkin.backend.system.modules.AntiCrash.showNotice('Re-enabled $count mod files', null);
		}));
	}
}
