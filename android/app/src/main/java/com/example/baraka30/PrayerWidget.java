package com.example.baraka30;
import android.app.*;
import android.appwidget.*;
import android.content.*;
import android.os.*;
import android.view.View;
import android.widget.RemoteViews;
import org.json.*;

public final class PrayerWidget extends AppWidgetProvider {
    private static final String REFRESH="com.example.baraka30.WIDGET_REFRESH";
    private static SharedPreferences prefs(Context c){return c.getSharedPreferences("prayer_widget",0);}
    // Use the same offline labels as Flutter, including when the app is closed.
    static JSONObject labels(Context c) {
        try {
            return new JSONObject(prefs(c).getString("labels", "{}"));
        } catch (JSONException ignored) {
            return new JSONObject();
        }
    }
    static String label(Context c, String key, String fallback) {
        return labels(c).optString(key, fallback);
    }
    static void save(Context c,JSONObject plan){
        JSONObject labels = plan.optJSONObject("labels");
        if (labels != null) {
            prefs(c).edit().putString("labels", labels.toString()).apply();
            AppWidgetManager manager = AppWidgetManager.getInstance(c);
            int[] ids = manager.getAppWidgetIds(new ComponentName(c, AdhkarWidget.class));
            if (ids.length > 0) new AdhkarWidget().onUpdate(c, manager, ids);
        }
        prefs(c).edit().putString("plan",plan.toString()).apply();
        render(c);
    }
    static PendingIntent jump(Context c,int index){
        Intent open=new Intent(c,MainActivity.class).setAction("com.example.baraka30.TAB."+index)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP|Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra("tab",index);
        return PendingIntent.getActivity(c,4600+index,open,AzanReceiver.FLAGS);
    }
    @Override public void onUpdate(Context c,AppWidgetManager m,int[] ids){render(c);}
    @Override public void onReceive(Context c,Intent intent){
        super.onReceive(c,intent);
        String a=intent.getAction();
        if(REFRESH.equals(a)||Intent.ACTION_BOOT_COMPLETED.equals(a)||Intent.ACTION_TIME_CHANGED.equals(a)
          ||Intent.ACTION_TIMEZONE_CHANGED.equals(a)||AppWidgetManager.ACTION_APPWIDGET_DISABLED.equals(a))render(c);
    }
    static void render(Context c){
        try{
            AppWidgetManager manager=AppWidgetManager.getInstance(c);
            int[] ids=manager.getAppWidgetIds(new ComponentName(c,PrayerWidget.class));
            PendingIntent refresh=PendingIntent.getBroadcast(c,4680,new Intent(c,PrayerWidget.class)
                .setAction(REFRESH),AzanReceiver.FLAGS);
            AlarmManager alarm=c.getSystemService(AlarmManager.class);
            alarm.cancel(refresh);
            if(ids.length==0)return;
            JSONObject plan=new JSONObject(prefs(c).getString("plan","{}"));
            JSONArray events=plan.optJSONArray("events");
            boolean am=plan.optBoolean("am");
            long now=System.currentTimeMillis();
            JSONObject next=null;
            if(events!=null)for(int n=0;n<events.length();n++){
                JSONObject row=events.getJSONObject(n);
                if(row.getLong("at")>now){next=row;break;}
            }
            RemoteViews layout=new RemoteViews(c.getPackageName(),R.layout.prayer_widget);
            layout.setTextViewText(R.id.prayer_name,next==null?(PrayerWidget.label(c, "Open prayer times", am?"የሰላት ሰዓት ክፈት":"Open prayer times")):
              next.getString("name")+" · "+next.getString("clock"));
            layout.setTextViewText(R.id.open_quran,PrayerWidget.label(c, "Quran", am?"ቁርአን":"Quran"));
            layout.setTextViewText(R.id.open_adhkar,PrayerWidget.label(c, "Adhkar", am?"አዝካር":"Adhkar"));
            layout.setOnClickPendingIntent(R.id.open_prayer,jump(c,2));
            layout.setOnClickPendingIntent(R.id.open_quran,jump(c,1));
            layout.setOnClickPendingIntent(R.id.open_adhkar,jump(c,3));
            layout.setOnClickPendingIntent(R.id.refresh_widget,refresh);
            layout.setViewVisibility(R.id.time_left,next!=null && Build.VERSION.SDK_INT>=24?View.VISIBLE:View.GONE);
            if(next!=null){
                long at=next.getLong("at");
                if(Build.VERSION.SDK_INT>=24){
                    layout.setChronometerCountDown(R.id.time_left,true);
                    layout.setChronometer(R.id.time_left,SystemClock.elapsedRealtime()+at-now,null,true);
                }
                alarm.set(AlarmManager.RTC,at,refresh);
            }
            manager.updateAppWidget(ids,layout);
        }catch(Exception e){android.util.Log.w("Baraka","Widget refresh unavailable");}
    }
}
