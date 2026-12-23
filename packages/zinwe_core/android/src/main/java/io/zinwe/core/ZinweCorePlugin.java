package io.zinwe.core;

import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;

import androidx.annotation.NonNull;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.PluginRegistry;

/**
 * MB6: the notification side of zinwe_core (specs/v20.md section 3.1).
 * Channel {@code io.zinwe.core/notify}: createChannels, show, cancel,
 * takeLaunchLink, setBackgroundEntry.
 */
public final class ZinweCorePlugin
        implements FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware,
        PluginRegistry.NewIntentListener {

    static final String EXTRA_LINK = "io.zinwe.core.LINK";
    static final String EXTRA_KIND = "io.zinwe.core.KIND";
    static final String EXTRA_NONCE = "io.zinwe.core.NONCE";
    static final String PREF_NONCE = "open_nonce";
    static final String PREFS = "io.zinwe.core.notify";
    static final String PREF_HANDLE = "dispatcher_handle";
    static final String PREF_APP = "app";

    private MethodChannel channel;
    private Context context;
    private ActivityPluginBinding activity;
    private Map<String, Object> launch;

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        context = binding.getApplicationContext();
        channel = new MethodChannel(binding.getBinaryMessenger(), "io.zinwe.core/notify");
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
        channel = null;
    }

    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding binding) {
        activity = binding;
        binding.addOnNewIntentListener(this);
        read(binding.getActivity().getIntent());
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
        onDetachedFromActivity();
    }

    @Override
    public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding binding) {
        onAttachedToActivity(binding);
    }

    @Override
    public void onDetachedFromActivity() {
        if (activity != null) activity.removeOnNewIntentListener(this);
        activity = null;
    }

    @Override
    public boolean onNewIntent(@NonNull Intent intent) {
        read(intent);
        return false;
    }

    /**
     * Keeps the link of a tapped app-drawn notification, once. The launcher
     * activity is exported, so any app can start it with these extras: a
     * link counts only when it carries this install's nonce, which only the
     * app's own notifications hold (a1c #16).
     */
    private void read(Intent intent) {
        if (intent == null || !intent.hasExtra(EXTRA_LINK)) return;
        String nonce = intent.getStringExtra(EXTRA_NONCE);
        boolean ours = nonce != null && context != null
                && MessageDigest.isEqual(
                        nonce.getBytes(StandardCharsets.UTF_8),
                        Notifications.openNonce(context).getBytes(StandardCharsets.UTF_8));
        if (ours) {
            Map<String, Object> m = new HashMap<>();
            m.put("link", intent.getStringExtra(EXTRA_LINK));
            m.put("kind", intent.getStringExtra(EXTRA_KIND));
            launch = m;
        }
        intent.removeExtra(EXTRA_LINK);
        intent.removeExtra(EXTRA_KIND);
        intent.removeExtra(EXTRA_NONCE);
    }

    @Override
    @SuppressWarnings("unchecked")
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        try {
            switch (call.method) {
                case "createChannels":
                    Notifications.createChannels(context, (List<Map<String, Object>>) call.arguments);
                    result.success(null);
                    break;
                case "show":
                    Notifications.show(context, (Map<String, Object>) call.arguments);
                    result.success(null);
                    break;
                case "cancel":
                    Notifications.cancel(context, call.argument("tag"));
                    result.success(null);
                    break;
                case "takeLaunchLink":
                    Map<String, Object> l = launch;
                    launch = null;
                    result.success(l);
                    break;
                case "setBackgroundEntry":
                    Number handle = call.argument("handle");
                    String app = call.argument("app");
                    SharedPreferences.Editor e =
                            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit();
                    if (handle != null) e.putLong(PREF_HANDLE, handle.longValue());
                    if (app != null) e.putString(PREF_APP, app);
                    e.apply();
                    result.success(null);
                    break;
                default:
                    result.notImplemented();
            }
        } catch (RuntimeException ex) {
            // Type only: never the notification text.
            result.error("notify_failed", ex.getClass().getSimpleName(), null);
        }
    }
}
