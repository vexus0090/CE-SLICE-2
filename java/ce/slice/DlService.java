package ce.slice;

import android.app.Activity;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.IBinder;

import org.haxe.extension.Extension;

/**
 * Servicio en primer plano para que las descargas de mods sigan con la app minimizada.
 * Solo mantiene vivo el proceso y muestra la notificacion; la descarga la hacen los hilos de Haxe (GBClient).
 * Se usa desde Haxe por JNI.
 */
public class DlService extends Service {
	static final String CH = "ce_slice_dl";
	static volatile boolean running = false;

	@Override
	public int onStartCommand(Intent i, int flags, int startId) {
		String t = i != null && i.getStringExtra("t") != null ? i.getStringExtra("t") : "CE-SLICE";
		String x = i != null && i.getStringExtra("x") != null ? i.getStringExtra("x") : "Descargando...";
		int p = i != null ? i.getIntExtra("p", -1) : -1;
		try {
			Notification n = build(this, t, x, p, true);
			if (Build.VERSION.SDK_INT >= 29) startForeground(1, n, 1); // 1 = FOREGROUND_SERVICE_TYPE_DATA_SYNC
			else startForeground(1, n);
			running = true;
		} catch (Throwable e) {
			running = false;
		}
		return START_NOT_STICKY;
	}

	@Override
	public void onDestroy() {
		running = false;
		super.onDestroy();
	}

	@Override
	public IBinder onBind(Intent intent) {
		return null;
	}

	static void ensureChannel(Context c) {
		if (Build.VERSION.SDK_INT < 26) return;
		NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
		if (nm.getNotificationChannel(CH) == null) {
			NotificationChannel ch = new NotificationChannel(CH, "Descargas de mods", NotificationManager.IMPORTANCE_LOW);
			nm.createNotificationChannel(ch);
		}
	}

	static Notification build(Context c, String t, String x, int p, boolean ongoing) {
		Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(c, CH) : new Notification.Builder(c);
		b.setSmallIcon(ongoing ? android.R.drawable.stat_sys_download : android.R.drawable.stat_sys_download_done);
		b.setContentTitle(t);
		b.setContentText(x);
		b.setOngoing(ongoing);
		b.setOnlyAlertOnce(true);
		if (!ongoing) b.setAutoCancel(true);
		if (ongoing) {
			if (p >= 0) b.setProgress(100, Math.min(100, p), false);
			else b.setProgress(0, 0, true);
		}
		try {
			Intent li = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
			if (li != null) b.setContentIntent(PendingIntent.getActivity(c, 0, li, Build.VERSION.SDK_INT >= 23 ? PendingIntent.FLAG_IMMUTABLE : 0));
		} catch (Throwable e) {}
		return b.build();
	}

	/** Muestra / actualiza la notificacion de progreso (arranca el servicio si hace falta). */
	public static void update(String t, String x, int p) {
		try {
			Context c = Extension.mainContext;
			if (c == null) return;
			ensureChannel(c);
			if (running) {
				((NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE)).notify(1, build(c, t, x, p, true));
				return;
			}
			Intent in = new Intent(c, DlService.class);
			in.putExtra("t", t);
			in.putExtra("x", x);
			in.putExtra("p", p);
			if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(in);
			else c.startService(in);
		} catch (Throwable e) {}
	}

	/** Termina el servicio y deja un aviso final (t == null: sin aviso). */
	public static void stop(String t, String x) {
		try {
			Context c = Extension.mainContext;
			if (c == null) return;
			c.stopService(new Intent(c, DlService.class));
			running = false;
			if (t != null) {
				ensureChannel(c);
				((NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE)).notify(2, build(c, t, x, -1, false));
			}
		} catch (Throwable e) {}
	}

	/** Android 13+: pide permiso para mostrar notificaciones (si no lo dan, la descarga igual sigue). */
	public static void askPermission() {
		try {
			Activity a = Extension.mainActivity;
			if (a == null || Build.VERSION.SDK_INT < 33) return;
			if (a.checkSelfPermission("android.permission.POST_NOTIFICATIONS") != PackageManager.PERMISSION_GRANTED)
				a.requestPermissions(new String[] { "android.permission.POST_NOTIFICATIONS" }, 4242);
		} catch (Throwable e) {}
	}
}
