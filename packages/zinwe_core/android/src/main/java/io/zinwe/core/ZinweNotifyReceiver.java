package io.zinwe.core;

import android.app.KeyguardManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Handler;
import android.os.Looper;

import java.util.HashMap;
import java.util.Map;

import io.flutter.FlutterInjector;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.embedding.engine.dart.DartExecutor;
import io.flutter.embedding.engine.loader.FlutterLoader;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.view.FlutterCallbackInformation;

/**
 * An Approve / Decline tap (core section 5.5). Android 12+ only delivers it
 * after the phone was unlocked (setAuthenticationRequired); older phones
 * deliver it locked, so the tap carries "locked" and Dart refuses to send
 * then. Runs the Dart
 * {@code zinweNotifyDispatcher} in a headless engine, hands it the tap and
 * finishes when it says done, or after {@link #LIMIT_MS}.
 */
public final class ZinweNotifyReceiver extends BroadcastReceiver {
    static final long LIMIT_MS = 9000;

    @Override
    public void onReceive(Context context, Intent intent) {
        Context app = context.getApplicationContext();
        SharedPreferences prefs =
                app.getSharedPreferences(ZinweCorePlugin.PREFS, Context.MODE_PRIVATE);
        long handle = prefs.getLong(ZinweCorePlugin.PREF_HANDLE, 0);
        if (handle == 0 || intent == null) return;
        Map<String, Object> tap = new HashMap<>();
        tap.put("app", prefs.getString(ZinweCorePlugin.PREF_APP, "zinwe_business"));
        tap.put("tag", intent.getStringExtra("tag"));
        tap.put("workLogId", intent.getIntExtra("workLogId", 0));
        tap.put("action", intent.getStringExtra("action"));
        tap.put("title", intent.getStringExtra("title"));
        tap.put("link", intent.getStringExtra("link"));
        tap.put("approvalType", intent.getStringExtra("approvalType"));
        // Android 7-11 ignore setAuthenticationRequired: on a locked phone the
        // tap still arrives here. The Dart side then never sends the answer;
        // it redraws the ask with "Unlock your phone to answer" (a1c #12).
        tap.put("locked", isLocked(app));
        PendingResult pending = goAsync();
        Handler main = new Handler(Looper.getMainLooper());
        main.post(() -> run(app, handle, tap, pending, main));
    }

    /** True while the keyguard is up on a phone with a secure lock. */
    static boolean isLocked(Context c) {
        KeyguardManager km = (KeyguardManager) c.getSystemService(Context.KEYGUARD_SERVICE);
        return km != null && km.isDeviceLocked();
    }

    private static void run(
            Context c, long handle, Map<String, Object> tap, PendingResult pending, Handler main) {
        FlutterLoader loader = FlutterInjector.instance().flutterLoader();
        loader.startInitialization(c);
        loader.ensureInitializationCompleteAsync(c, null, main, () -> {
            FlutterCallbackInformation info =
                    FlutterCallbackInformation.lookupCallbackInformation(handle);
            if (info == null) {
                pending.finish();
                return;
            }
            FlutterEngine engine = new FlutterEngine(c);
            MethodChannel ch = new MethodChannel(
                    engine.getDartExecutor().getBinaryMessenger(),
                    "io.zinwe.core/notify_background");
            boolean[] finished = {false};
            Runnable finish = () -> {
                if (finished[0]) return;
                finished[0] = true;
                ch.setMethodCallHandler(null);
                engine.destroy();
                pending.finish();
            };
            ch.setMethodCallHandler((call, result) -> {
                switch (call.method) {
                    case "ready":
                        result.success(tap);
                        break;
                    case "done":
                        result.success(null);
                        main.post(finish);
                        break;
                    default:
                        result.notImplemented();
                }
            });
            main.postDelayed(finish, LIMIT_MS);
            engine.getDartExecutor().executeDartCallback(new DartExecutor.DartCallback(
                    c.getAssets(), loader.findAppBundlePath(), info));
        });
    }
}
