package com.example.baraka30;

import android.app.*;
import android.content.*;
import android.os.Build;
import java.util.TimeZone;
import org.json.*;

public final class AzanReceiver extends BroadcastReceiver {
    static final String PLAY="com.example.baraka30.AZAN";
    static final String BACKUP=PLAY+".BACKUP";
    static final String STOP=PLAY+".STOP";
    static final String CHANNEL="baraka_azan_v1";
    static final int ALERT=4061;
    static final int FLAGS=PendingIntent.FLAG_IMMUTABLE|PendingIntent.FLAG_UPDATE_CURRENT;

    static boolean exact(Context c) {
        return Build.VERSION.SDK_INT<31 || c.getSystemService(AlarmManager.class).canScheduleExactAlarms();
    }
    static boolean fullScreen(Context c) {
        return Build.VERSION.SDK_INT<34 || c.getSystemService(NotificationManager.class).canUseFullScreenIntent();
    }
    static boolean notifications(Context c) {
        NotificationManager manager=c.getSystemService(NotificationManager.class);
        if (Build.VERSION.SDK_INT>=24 && !manager.areNotificationsEnabled()) return false;
        if (Build.VERSION.SDK_INT>=26) {
            NotificationChannel channel=manager.getNotificationChannel(CHANNEL);
            if (channel!=null && channel.getImportance()==NotificationManager.IMPORTANCE_NONE) return false;
        }
        return true;
    }
    static void channel(Context c) {
        if (Build.VERSION.SDK_INT>=26) {
            NotificationChannel channel=new NotificationChannel(CHANNEL,"Azan alarms",NotificationManager.IMPORTANCE_HIGH);
            channel.setSound(null,null);
            channel.setLockscreenVisibility(Notification.VISIBILITY_PRIVATE);
            c.getSystemService(NotificationManager.class).createNotificationChannel(channel);
        }
    }
    private static SharedPreferences prefs(Context c) {
        return c.getSharedPreferences("azan_queue",Context.MODE_PRIVATE);
    }
    private static PendingIntent pending(Context c,String action,long at) {
        return PendingIntent.getBroadcast(c,ALERT,new Intent(c,AzanReceiver.class)
            .setAction(action).putExtra("at",at),FLAGS);
    }

    // This receiver and Flutter's platform channel run on the same main thread.
    // Only the next event and its non-audio recovery alarm occupy system slots.
    static void replace(Context c,JSONObject plan) throws Exception {
        if (plan.optBoolean("requireExact") && (!exact(c) || !notifications(c))) throw new SecurityException();
        plan.put("zone", TimeZone.getDefault().getID());
        plan.remove("requireExact");
        persist(c,plan);
        arm(c,plan);
    }
    private static void persist(Context c,JSONObject plan) {
        if(!prefs(c).edit().putString("plan",plan.toString()).commit()) throw new IllegalStateException();
    }
    private static void arm(Context c,JSONObject plan) throws Exception {
        AlarmManager m=c.getSystemService(AlarmManager.class);
        m.cancel(pending(c,PLAY,0));
        m.cancel(pending(c,BACKUP,0));
        JSONArray events=plan.getJSONArray("events");
        long now=System.currentTimeMillis();
        while(events.length()>0 && events.getJSONObject(0).getLong("at")<=now) events.remove(0);
        persist(c,plan);
        if(events.length()==0) return;
        long at=events.getJSONObject(0).getLong("at");
        boolean precise=exact(c);
        m.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,at+(precise?120000L:0L),pending(c,BACKUP,at));
        if(precise) m.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,at,pending(c,PLAY,at));
    }

    @Override public void onReceive(Context c,Intent intent) {
        String action=intent.getAction();
        if (STOP.equals(action)) {
            if(AzanService.current==intent.getLongExtra("at",-1)) c.stopService(new Intent(c,AzanService.class));
            return;
        }
        try {
            if(AlarmHealth.TEST.equals(action)){ AlarmHealth.fire(c,intent);return; }
            if(Intent.ACTION_BOOT_COMPLETED.equals(action)) AlarmHealth.cancel(c);
            String raw=prefs(c).getString("plan",null);
            if(raw==null)return;
            JSONObject plan=new JSONObject(raw);
            JSONArray events=plan.getJSONArray("events");
            if(plan.optBoolean("localZone") && !TimeZone.getDefault().getID().equals(plan.optString("zone"))) {
                plan.put("events",new JSONArray());
                arm(c,plan);
                return;
            }
            if(!PLAY.equals(action) && !BACKUP.equals(action)) { arm(c,plan);return; }
            if(events.length()==0)return;
            JSONObject item=events.getJSONObject(0);
            long at=item.getLong("at"), late=System.currentTimeMillis()-at;
            if(at!=intent.getLongExtra("at",0))return;
            if(late<0){ arm(c,plan);return; }
            events.remove(0);
            arm(c,plan);
            if(late>10*60000 || !notifications(c) || AlarmHealth.muted(c))return;
            for(String key:new String[]{"voice","fajr","volume","am","popup"}) item.put(key,plan.get(key));
            item.put("fade",plan.optBoolean("fade"));
            item.put("reduced",plan.optBoolean("reduced"));
            deliver(c,item,PLAY.equals(action) && late<90000);
        } catch(Exception failure) { android.util.Log.w("Baraka","Unable to restore Azan"); }
    }
    static void deliver(Context c,JSONObject item,boolean timely) {
            if(!notifications(c))return;
            channel(c);
            if(timely && AzanPlayer.audible(c)){
                try {
                    Intent start=new Intent(c,AzanService.class).putExtra("event",item.toString());
                    if(Build.VERSION.SDK_INT>=26)c.startForegroundService(start);
                    else c.startService(start);
                    return;
                } catch(RuntimeException ignored) { /* The visible reminder remains available. */ }
            }
            fallback(c,item);
    }
    static void fallback(Context c,JSONObject event) {
        if(!notifications(c))return;
        try {
            boolean am=event.optBoolean("am");
            Notification.Builder b=builder(c)
                .setContentTitle(event.optString("name")+" · "+event.optString("clock"))
                .setContentText(PrayerWidget.label(c, "Prayer time · Audio unavailable or silenced", am?"የሰላት ሰዓት · ድምፅ የለም":"Prayer time · Audio unavailable or silenced"))
                .setContentIntent(PendingIntent.getActivity(c,ALERT+1,new Intent(c,MainActivity.class),FLAGS))
                .setAutoCancel(true);
            if(Build.VERSION.SDK_INT>=26)b.setTimeoutAfter(600000);
            c.getSystemService(NotificationManager.class).notify(ALERT+1,b.build());
        }catch(RuntimeException ignored) { }
    }
    static Notification.Builder builder(Context c) {
        Notification.Builder b=Build.VERSION.SDK_INT>=26 ? new Notification.Builder(c,CHANNEL) : new Notification.Builder(c);
        return b.setSmallIcon(R.drawable.ic_azan).setCategory(Notification.CATEGORY_ALARM)
            .setColor(0xff254fb3).setPriority(Notification.PRIORITY_MAX)
            .setVisibility(Notification.VISIBILITY_PRIVATE);
    }
}
