package funkin.backend.utils;

/**
 * Textos de respaldo del menu de opciones: se usan SOLO si el archivo de idioma no los trae
 * (por ejemplo si Options.xml no se pudo leer). No pisan a los del idioma.
 */
class DefaultStrings {
	public static function get(lang:String):Map<String, String> {
		var es = lang == "es";
		var m:Map<String, String> = [];
		function a(id:String, en:String, esT:String) m.set(id, es ? esT : en);
		a("optionsMenu.desc-missing", "No Description", "Sin descripcion");
		a("optionsMenu.advanced", "Advanced", "Avanzado");
		a("optionsMenu.header.title", "Options Menu", "Menu de opciones");
		a("optionsMenu.header.desc", "Select a category to continue.", "Elige una categoria para continuar.");
		a("optionsTree.controls-name", "Controls", "Controles");
		a("optionsTree.controls-desc", "Change Controls for Player 1 and Player 2!", "Cambia los controles del jugador 1 y 2.");
		a("optionsTree.gameplay-name", "Gameplay", "Jugabilidad");
		a("optionsTree.gameplay-desc", "Change Gameplay options such as Downscroll, Scroll Speed, Naughtyness...", "Opciones de juego como Downscroll, velocidad, etc.");
		a("optionsTree.appearance-name", "Appearance", "Apariencia");
		a("optionsTree.appearance-desc", "Change Appearance options such as Flashing menus, FPS counter...", "Opciones visuales como luces, contador de FPS, etc.");
		a("optionsTree.language-name", "Language", "Idioma");
		a("optionsTree.language-desc", "Change the language of the engine.", "Cambia el idioma del motor.");
		a("optionsTree.mobile-name", "Mobile", "Movil");
		a("optionsTree.mobile-desc", "Touch controls, hitbox, haptics and storage options.", "Controles tactiles, hitbox, vibracion y almacenamiento.");
		a("optionsTree.miscellaneous-name", "Miscellaneous", "Varios");
		a("optionsTree.miscellaneous-desc", "Other options.", "Otras opciones.");
		a("optionsTree.debug-name", "Debug", "Depuracion");
		a("optionsTree.debug-desc", "Options for developers and mod makers.", "Opciones para desarrolladores y creadores de mods.");

		a("MobileOptions.controlStyle-name", "Control Style", "Estilo de controles");
		a("MobileOptions.controlStyle-desc", "Codename uses the hitbox mode you pick below. V-Slice turns on Arrows mode, Downscroll and Invisible Hitbox for you (big strums as buttons).", "Codename usa el modo de hitbox que elijas abajo. V-Slice activa solo el modo Arrows, el Downscroll y el Hitbox invisible (strums grandes como botones).");
		a("MobileOptions.touchDot-name", "Touch Dot", "Punto tactil");
		a("MobileOptions.touchDot-desc", "Shows a purple dot (with a direction arrow) that follows your fingers, like FNF Mobile.", "Muestra el punto morado (con flecha de direccion) que sigue tus dedos, como en FNF Mobile.");
		a("MobileOptions.touchDotSize-name", "Touch Dot Size", "Tamano del punto tactil");
		a("MobileOptions.modMenusOriginal-name", "Mod Menus: Original Screen", "Menus de mods: pantalla original");
		a("MobileOptions.modMenusOriginal-desc", "Custom menus made by mods use the original 16:9 screen (with side bars) even when Screen Style is Full. Gameplay keeps your Screen Style.", "Los menus personalizados de mods usan la pantalla original 16:9 (con barras) aunque el estilo sea Full. El gameplay mantiene tu estilo de pantalla.");
		a("MobileOptions.capHugeTextures-name", "Shrink Huge Textures", "Reducir texturas gigantes");
		a("MobileOptions.capHugeTextures-desc", "Shrinks giant mod images (over 4096 px) and soft ASTC glows when loading. Less memory, shorter load times and smoother glows. Takes effect on the next load.", "Reduce al cargar las imagenes gigantes de mods (mas de 4096 px) y los glows ASTC suaves. Menos memoria, cargas mas cortas y glows mas suaves. Se aplica en la siguiente carga.");
		a("MobileOptions.touchDotSize-desc", "Size of the touch dot in percent (applies to new touches).", "Tamano del punto en porcentaje (se aplica a los toques nuevos).");
		a("MobileOptions.antiCrash-name", "Anti-Crash", "Anti-Crash");
		a("MobileOptions.antiCrash-desc", "Catches errors instead of closing the game and shows a notice.", "Atrapa los errores en vez de cerrar el juego y muestra un aviso.");
		a("MobileOptions.storageInfo-name", "Storage Info", "Info de almacenamiento");
		a("MobileOptions.storageInfo-desc", "Shows where the mods and assets are stored.", "Muestra donde estan guardados los mods y assets.");
		a("MobileOptions.reextractAssets-name", "Re-extract Assets", "Volver a extraer assets");
		a("MobileOptions.reextractAssets-desc", "Extracts the game assets again on the next start. Use it if a menu or text looks broken.", "Vuelve a extraer los assets al reiniciar. Usalo si un menu o un texto sale roto.");
		a("MobileOptions.resetModFiles-name", "Re-enable Mod Files", "Reactivar archivos de mods");
		a("MobileOptions.resetModFiles-desc", "Re-enables the mod files that Anti-Crash blocked.", "Reactiva los archivos de mods que bloqueo el Anti-Crash.");
		a("MobileOptions.hitboxColors-name", "Hitbox Colors", "Colores del hitbox");
		a("MobileOptions.hitboxColors-desc", "Color palette of the hitbox lanes.", "Paleta de colores de los carriles del hitbox.");
		a("MobileOptions.haptics-name", "Haptics", "Vibracion");
		a("MobileOptions.haptics-desc", "Vibrates when you hit or miss notes.", "Vibra al acertar o fallar notas.");
		a("MobileOptions.hapticsIntensity-name", "Haptics Intensity", "Intensidad de vibracion");
		a("MobileOptions.hapticsIntensity-desc", "How strong the vibration is.", "Que tan fuerte vibra.");
		return m;
	}
}
