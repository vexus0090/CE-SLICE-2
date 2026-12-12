package ce.slice;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;

import com.github.junrar.Junrar;
import org.apache.commons.compress.archivers.sevenz.SevenZArchiveEntry;
import org.apache.commons.compress.archivers.sevenz.SevenZFile;

/** Extrae .rar y .7z para el descargador de mods (se llama desde Haxe por JNI). Devuelve "" si salio bien o el error. */
public class GBArchive {
	public static String extract(String archivePath, String destDir) {
		try {
			File dest = new File(destDir);
			dest.mkdirs();
			String low = archivePath.toLowerCase();
			if (low.endsWith(".rar")) {
				Junrar.extract(new File(archivePath), dest);
			} else if (low.endsWith(".7z")) {
				extract7z(new File(archivePath), dest);
			} else {
				return "formato no soportado";
			}
			return "";
		} catch (Throwable t) {
			return t.toString();
		}
	}

	private static void extract7z(File archive, File dest) throws Exception {
		String destPath = dest.getCanonicalPath() + File.separator;
		SevenZFile sz = new SevenZFile(archive);
		try {
			SevenZArchiveEntry e;
			byte[] buf = new byte[65536];
			while ((e = sz.getNextEntry()) != null) {
				File out = new File(dest, e.getName());
				// nunca escribir fuera de la carpeta destino
				if (!out.getCanonicalPath().startsWith(destPath)) continue;
				if (e.isDirectory()) {
					out.mkdirs();
					continue;
				}
				File parent = out.getParentFile();
				if (parent != null) parent.mkdirs();
				OutputStream fo = new FileOutputStream(out);
				try {
					int n;
					while ((n = sz.read(buf)) > 0) fo.write(buf, 0, n);
				} finally {
					fo.close();
				}
			}
		} finally {
			sz.close();
		}
	}
}
