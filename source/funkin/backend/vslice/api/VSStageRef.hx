package funkin.backend.vslice.api;

import hscript.IHScriptCustomBehaviour;
import hscript.IHScriptCustomClassBehaviour;

/**
 * `currentStage` visto desde otro script. hscript deja leer las variables de un stage con script pero no
 * escribirlas desde fuera ("Invalid field"), asi que se escriben con el metodo `__vsset_` que agrega `patchSource`.
 */
class VSStageRef implements IHScriptCustomBehaviour {
	public var target:Dynamic;

	public function new(target:Dynamic) {
		this.target = target;
	}

	function scripted(name:String):Dynamic {
		if (!(target is IHScriptCustomClassBehaviour)) return null;
		try return cast(target, IHScriptCustomClassBehaviour).hget(name) catch (e:Dynamic) {}
		return null;
	}

	public function hget(name:String):Dynamic {
		var v = scripted(name);
		return v != null ? v : Reflect.getProperty(target, name);
	}

	public function hset(name:String, val:Dynamic):Dynamic {
		var setter = scripted("__vsset_" + name);
		if (setter != null && Reflect.isFunction(setter)) Reflect.callMethod(target, setter, [val]);
		else Reflect.setProperty(target, name, val);
		return val;
	}
}
