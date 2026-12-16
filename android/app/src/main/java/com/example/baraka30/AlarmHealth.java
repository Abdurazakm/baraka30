package com.example.baraka30;

import android.app.*;
import android.content.*;
import android.media.AudioManager;
import android.os.*;
import org.json.*;
import java.util.*;

final class AlarmHealth {
    static final String TEST = "com.example.baraka30.AZAN_TEST";
    private static SharedPreferences prefs(Context c) {
        return c.getSharedPreferences("azan_queue",Context.MODE_PRIVATE);
    }
    static Map<String,Object> inspect(Context c)throws Exception {
        Map<String,Object> state=new HashMap<>();
        long now=System.currentTimeMillis();
        SharedPreferences p=prefs(c);
        PowerManager power=c.getSystemService(PowerManager.class);
        ActivityManager app=c.getSystemService(ActivityManager.class);
        NotificationManager manager=c.getSystemService(NotificationManager.class);
        AudioManager audio=c.getSystemService(AudioManager.class);
        state.put("exact",AzanReceiver.exact(c));
        state.put("notify",AzanReceiver.notifications(c));
        state.put("screen",AzanReceiver.fullScreen(c));
        state.put("sound",AzanPlayer.audible(c));
        state.put("restricted",Build.VERSION.SDK_INT>=28 && app.isBackgroundRestricted());
        state.put("battery",power.isPowerSaveMode());
        state.put("volume",audio.getStreamVolume(AudioManager.STREAM_ALARM));
        state.put("maxVolume",audio.getStreamMaxVolume(AudioManager.STREAM_ALARM));
        state.put("dnd",manager.getCurrentInterruptionFilter()!=NotificationManager.INTERRUPTION_FILTER_ALL);
        state.put("silent",audio.getRingerMode()!=AudioManager.RINGER_MODE_NORMAL);
        state.put("quiet",p.getLong("quiet",0));
        state.put("test",p.getLong("test",0));
        state.put("lastTest",p.getLong("lastTest",0));
        if(Build.VERSION.SDK_INT>=26){
            NotificationChannel channel=manager.getNotificationChannel(AzanReceiver.CHANNEL);
            state.put("banner",channel==null || channel.getImportance()>=NotificationManager.IMPORTANCE_HIGH);
        }
        JSONObject plan=new JSONObject(p.getString("plan","{}"));
        JSONArray events=plan.optJSONArray("events");
        if(events!=null && events.length()>0) {
            JSONObject first=events.getJSONObject(0);
            state.put("next",first.getLong("at"));
            state.put("name",first.getString("name"));
            state.put("clock",first.getString("clock"));
            state.put("through",events.getJSONObject(events.length()-1).getLong("at"));
            state.put("popup",plan.optBoolean("popup"));
            state.put("stale",first.getLong("at")<=now);
        }
        state.put("zone",TimeZone.getDefault().getID());
        return state;
    }
    private static PendingIntent testIntent(Context c,long time) {
        return PendingIntent.getBroadcast(c,4198,new Intent(c,AzanReceiver.class)
            .setAction(TEST).putExtra("at",time),AzanReceiver.FLAGS);
    }
    static void cancel(Context c) {
        c.getSystemService(AlarmManager.class).cancel(testIntent(c,0));
        prefs(c).edit().remove("test").remove("testOptions").apply();
    }
    static void schedule(Context c,JSONObject options)throws Exception{
        if(!AzanReceiver.notifications(c) || !AzanReceiver.exact(c) || muted(c))throw new IllegalStateException();
        long when=System.currentTimeMillis()+60000;
        long next=(long)inspect(c).getOrDefault("next",0L);
        if(AzanService.current!=0 || (next>when-60000 && next<when+600000))throw new IllegalStateException();
        cancel(c);
        if(!prefs(c).edit().putLong("test",when).putString("testOptions",options.toString()).commit())
            throw new IllegalStateException();
        try{
            c.getSystemService(AlarmManager.class).setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,when,testIntent(c,when));
        } catch(RuntimeException e){ cancel(c);throw e; }
    }
    static void fire(Context c,Intent i)throws Exception{
        SharedPreferences p=prefs(c);
        long at=p.getLong("test",0);
        if(at==0 || i.getLongExtra("at",-1)!=at)return;
        JSONObject event=new JSONObject(p.getString("testOptions","{}"));
        cancel(c);
        long now=System.currentTimeMillis();
        if(now<at || now-at>90000 || AzanService.current!=0 || muted(c))return;
        p.edit().putLong("lastTest",now).apply();
        event.put("key","test").put("at",at).put("name",PrayerWidget.label(c, "Test alarm", event.optBoolean("am")?"የሙከራ ማንቂያ":"Test alarm"))
            .put("clock",android.text.format.DateFormat.getTimeFormat(c).format(new Date(at)));
        AzanReceiver.deliver(c,event,true);
    }
    static void quiet(Context c,int minutes){
        long until=minutes<=0 ? 0 : System.currentTimeMillis()+Math.min(120,minutes)*60000L;
        prefs(c).edit().putLong("quiet",until).apply();
        if(minutes>0){
            cancel(c);
            c.stopService(new Intent(c,AzanService.class));
        }
    }
    static boolean muted(Context c){
        return prefs(c).getLong("quiet",0)>System.currentTimeMillis();
    }
}
