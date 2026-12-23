package io.zinwe.core;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.os.Build;

import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;

import java.security.SecureRandom;
import java.util.List;
import java.util.Map;

/** Draws Zinwe's own notifications (data-only pushes, approval answers). */
final class Notifications {
    private Notifications() {}

    static final int ID = 1;
    static final String ACTION_APPROVAL = "io.zinwe.core.APPROVAL";

    static void createChannels(Context c, List<Map<String, Object>> list) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || list == null) return;
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if (nm == null) return;
        for (Map<String, Object> m : list) {
            Object importance = m.get("importance");
            NotificationChannel ch = new NotificationChannel(
                    (String) m.get("id"),
                    (String) m.get("name"),
                    importance instanceof Number
                            ? ((Number) importance).intValue()
                            : NotificationManager.IMPORTANCE_HIGH);
            ch.setDescription((String) m.get("description"));
            // Section 3.1: the lock screen shows "New message" until unlocked.
            ch.setLockscreenVisibility(Notification.VISIBILITY_PRIVATE);
            if (Boolean.TRUE.equals(m.get("silent"))) {
                ch.setSound(null, null);
                ch.enableVibration(false);
            }
            nm.createNotificationChannel(ch);
        }
    }

    static void show(Context c, Map<String, Object> m) {
        String tag = (String) m.get("tag");
        String channel = (String) m.get("channel");
        String title = (String) m.get("title");
        String body = (String) m.get("body");
        String link = (String) m.get("link");
        String kind = (String) m.get("kind");
        String publicTitle = (String) m.get("publicTitle");
        Object workLog = m.get("workLogId");
        String approvalType = (String) m.get("approvalType");
        int icon = smallIcon(c);

        Notification publicVersion = new NotificationCompat.Builder(c, channel)
                .setSmallIcon(icon)
                .setContentTitle(appName(c))
                .setContentText(publicTitle)
                .build();
        NotificationCompat.Builder b = new NotificationCompat.Builder(c, channel)
                .setSmallIcon(icon)
                .setContentTitle(title)
                .setAutoCancel(true)
                .setContentIntent(open(c, tag, link, kind))
                .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
                .setPublicVersion(publicVersion);
        if (body != null) {
            b.setContentText(body).setStyle(new NotificationCompat.BigTextStyle().bigText(body));
        }
        if (workLog instanceof Number) {
            int id = ((Number) workLog).intValue();
            b.setPriority(NotificationCompat.PRIORITY_HIGH)
                    .setCategory(NotificationCompat.CATEGORY_REMINDER)
                    .addAction(action(c, tag, id, approvalType, "approve",
                            (String) m.get("approveLabel"), title, link))
                    .addAction(action(c, tag, id, approvalType, "decline",
                            (String) m.get("declineLabel"), title, link));
        }
        NotificationManagerCompat nm = NotificationManagerCompat.from(c);
        if (!nm.areNotificationsEnabled()) return;
        try {
            nm.notify(tag, ID, b.build());
        } catch (SecurityException ignored) {
            // POST_NOTIFICATIONS not granted: nothing to draw.
        }
    }

    static void cancel(Context c, String tag) {
        NotificationManagerCompat.from(c).cancel(tag, ID);
    }

    /**
     * Approve / Decline. setAuthenticationRequired: a locked phone must be
     * unlocked before the owner token is used (section 3.1).
     */
    private static NotificationCompat.Action action(
            Context c, String tag, int workLogId, String approvalType, String action,
            String label, String title, String link) {
        Intent i = new Intent(c, ZinweNotifyReceiver.class)
                .setAction(ACTION_APPROVAL + "." + action)
                .putExtra("tag", tag)
                .putExtra("workLogId", workLogId)
                .putExtra("approvalType", approvalType)
                .putExtra("action", action)
                .putExtra("title", title)
                .putExtra("link", link);
        PendingIntent pi = PendingIntent.getBroadcast(
                c, (tag + action).hashCode(), i,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        return new NotificationCompat.Action.Builder(0, label, pi)
                .setAuthenticationRequired(true)
                .setShowsUserInterface(false)
                .build();
    }

    /** Opens the app; the link (never a URL) is read by the Dart router. */
    private static PendingIntent open(Context c, String tag, String link, String kind) {
        Intent i = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
        if (i == null) i = new Intent();
        i.setPackage(c.getPackageName())
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra(ZinweCorePlugin.EXTRA_LINK, link == null ? "" : link)
                .putExtra(ZinweCorePlugin.EXTRA_KIND, kind)
                .putExtra(ZinweCorePlugin.EXTRA_NONCE, openNonce(c));
        return PendingIntent.getActivity(
                c, tag == null ? 0 : tag.hashCode(), i,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }

    /**
     * A random value made once per install and kept in private prefs. Only
     * the app's own notification intents carry it, so a link that another
     * app puts on an intent to the exported launcher activity is ignored
     * (a1c #16).
     */
    static synchronized String openNonce(Context c) {
        android.content.SharedPreferences p =
                c.getSharedPreferences(ZinweCorePlugin.PREFS, Context.MODE_PRIVATE);
        String n = p.getString(ZinweCorePlugin.PREF_NONCE, null);
        if (n == null || n.isEmpty()) {
            byte[] b = new byte[24];
            new SecureRandom().nextBytes(b);
            StringBuilder sb = new StringBuilder();
            for (byte x : b) sb.append(String.format("%02x", x & 0xff));
            n = sb.toString();
            p.edit().putString(ZinweCorePlugin.PREF_NONCE, n).apply();
        }
        return n;
    }

    private static int smallIcon(Context c) {
        int res = c.getResources().getIdentifier("ic_notification", "drawable", c.getPackageName());
        if (res != 0) return res;
        ApplicationInfo info = c.getApplicationInfo();
        return info.icon != 0 ? info.icon : android.R.drawable.stat_notify_chat;
    }

    private static CharSequence appName(Context c) {
        return c.getPackageManager().getApplicationLabel(c.getApplicationInfo());
    }
}
