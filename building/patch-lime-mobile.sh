#!/usr/bin/env bash
set -e

LIME_PATH="${1:-$(haxelib libpath lime)}"
BINDINGS="$LIME_PATH/project/src/graphics/opengl/OpenGLBindings.cpp"
# versiones nuevas de cne-lime movieron el archivo a project/src/bindings/opengl/
if [ ! -f "$BINDINGS" ] && [ -f "$LIME_PATH/project/src/bindings/opengl/OpenGLBindings.cpp" ]; then
	BINDINGS="$LIME_PATH/project/src/bindings/opengl/OpenGLBindings.cpp"
fi
if [ ! -f "$BINDINGS" ]; then
	FOUND="$(find "$LIME_PATH/project" -name OpenGLBindings.cpp 2>/dev/null | head -n 1)"
	if [ -n "$FOUND" ]; then BINDINGS="$FOUND"; fi
fi
BUILD_XML="$LIME_PATH/project/Build.xml"
SDL_SYSTEM="$LIME_PATH/project/src/backend/sdl/SDLSystem.cpp"
JNI_SOURCE="$LIME_PATH/project/src/system/JNI.cpp"

for file in "$BINDINGS" "$BUILD_XML"; do
	if [ ! -f "$file" ]; then
		echo "$file was not found."
		exit 1
	fi
done

if grep -q "LIME_MOBILE_CLEAR_DEPTH_PATCH" "$BINDINGS"; then
	echo "OpenGLBindings.cpp is already patched."
else
	# formato viejo: "glClearDepth (depth);" suelto
	perl -0pi -e 's/([ \t]*)glClearDepth \(depth\);/$1#ifdef LIME_OPENGL_GL\n$1glClearDepth (depth);\n$1#else\n$1glClearDepthf (depth);\n$1#endif/g' "$BINDINGS"
	# formato nuevo: "glClearDepth(depth);" dentro de lime_gl_clear_depth / hl_gl_clear_depth (las versiones "depthf" ya vienen protegidas)
	perl -0pi -e 's/((?:lime_gl_clear_depth|HL_NAME\(hl_gl_clear_depth\))\(float depth\)\s*\{\s*)glClearDepth\s*\(depth\);/$1#ifdef LIME_OPENGL_GL\nglClearDepth(depth);\n#else\nglClearDepthf(depth);\n#endif/g' "$BINDINGS"
	printf '\n#define LIME_MOBILE_CLEAR_DEPTH_PATCH\n' >> "$BINDINGS"
	echo "Patched OpenGLBindings.cpp for OpenGL ES."
fi

if grep -q '<set name="LIME_IMGUI" value="1" if="LIME_SDL" unless="android || ios || tvos" />' "$BUILD_XML"; then
	echo "Build.xml is already patched."
else
	perl -pi -e 's|<set name="LIME_IMGUI" value="1" if="LIME_SDL" />|<set name="LIME_IMGUI" value="1" if="LIME_SDL" unless="android \|\| ios \|\| tvos" />|' "$BUILD_XML"
	if ! grep -q 'unless="android || ios || tvos"' "$BUILD_XML"; then
		echo "Could not disable ImGui for mobile in Build.xml."
		exit 1
	fi
	echo "Disabled ImGui for mobile in Build.xml."
fi

if [ -f "$SDL_SYSTEM" ] && [ -f "$JNI_SOURCE" ] && grep -q "JNI::GetEnv ()" "$JNI_SOURCE"; then
	if grep -q "LIME_MOBILE_JNI_ENV_PATCH" "$SDL_SYSTEM"; then
		echo "SDLSystem.cpp is already patched."
	elif grep -q "JNI::GetEnv ()" "$SDL_SYSTEM"; then
		perl -0pi -e 's/([ \t]*)void \*JNI::GetEnv \(\) \{.*?\n\1\}\n/$1#ifndef ANDROID\n$1void *JNI::GetEnv () {\n\n$1\treturn 0;\n\n$1}\n$1#endif\n/s' "$SDL_SYSTEM"
		if [ "$(grep -c "JNI::GetEnv ()" "$SDL_SYSTEM")" != "1" ] || ! grep -q "#ifndef ANDROID" "$SDL_SYSTEM"; then
			echo "Could not remove the duplicated JNI::GetEnv from SDLSystem.cpp."
			exit 1
		fi
		printf '\n// LIME_MOBILE_JNI_ENV_PATCH\n' >> "$SDL_SYSTEM"
		echo "Removed the duplicated JNI::GetEnv from SDLSystem.cpp on Android."
	fi
fi

# --- Volumen propio: la app consume las teclas de volumen y cambia el volumen SIN mostrar la barra del sistema
# (el juego dibuja su propia barra estilo V-Slice en global.hx leyendo el volumen del telefono)
SDL_ACTIVITY="$LIME_PATH/templates/android/template/app/src/main/java/org/libsdl/app/SDLActivity.java"
if [ -f "$SDL_ACTIVITY" ]; then
	if ! grep -q "CE_SLICE_VOLUME" "$SDL_ACTIVITY"; then
		perl -0pi -e 's|(\s*)// Ignore certain special keys so they\x27re handled by Android|$1// CE_SLICE_VOLUME\n$1if (keyCode == KeyEvent.KEYCODE_VOLUME_DOWN \|\| keyCode == KeyEvent.KEYCODE_VOLUME_UP) {\n$1    if (event.getAction() == KeyEvent.ACTION_DOWN) {\n$1        try {\n$1            android.media.AudioManager ceAm = (android.media.AudioManager) getSystemService(android.content.Context.AUDIO_SERVICE);\n$1            int ceM = ceAm.getStreamMaxVolume(android.media.AudioManager.STREAM_MUSIC); int ceC = ceAm.getStreamVolume(android.media.AudioManager.STREAM_MUSIC);\n$1            int ceL = (ceC * 10 + ceM / 2) / ceM; ceL += (keyCode == KeyEvent.KEYCODE_VOLUME_UP ? 1 : -1); if (ceL < 0) ceL = 0; if (ceL > 10) ceL = 10;\n$1            ceAm.setStreamVolume(android.media.AudioManager.STREAM_MUSIC, (ceL * ceM + 5) / 10, 0);\n$1            java.io.FileWriter ceW = new java.io.FileWriter(new java.io.File(android.os.Environment.getExternalStorageDirectory(), ".CE-SLICE/.vol")); ceW.write(ceL + " 10 " + (keyCode == KeyEvent.KEYCODE_VOLUME_UP ? 1 : 0) + " " + System.currentTimeMillis()); ceW.close();\n$1        } catch (Exception ceEx) {}\n$1    }\n$1    return true;\n$1}\n$1// Ignore certain special keys so they\x27re handled by Android|' "$SDL_ACTIVITY"
		if grep -q "CE_SLICE_VOLUME" "$SDL_ACTIVITY"; then echo "Patched SDLActivity.java (volume keys)."; else echo "WARNING: could not patch SDLActivity.java for volume keys."; fi
	fi
else
	echo "WARNING: SDLActivity.java not found, volume keys keep the system panel."
fi
