package com.example.baraka30;

import android.app.*;
import android.content.*;
import android.os.*;
import org.json.JSONObject;

public final class AzanService extends Service {
    static long current;
    private AzanPlayer player;
    private final BroadcastReceiver unplug=new BroadcastReceiver(){
        @Override public void onReceive(Context c,Intent i){stopSelf();}
    };
    @Override public void onCreate(){
        super.onCreate();
        IntentFilter filter=new IntentFilter(android.media.AudioManager.ACTION_AUDIO_BECOMING_NOISY);
        if(Build.VERSION.SDK_INT>=33)registerReceiver(unplug,filter,RECEIVER_NOT_EXPORTED);
        else registerReceiver(unplug,filter);
    }
    @Override public int onStartCommand(Intent intent,int flags,int startId) {
        try {
            JSONObject event=new JSONObject(intent.getStringExtra("event"));
            boolean am=event.optBoolean("am");
            long at=event.getLong("at");
            if(player!=null)player.close();
            current=at;
            AzanReceiver.channel(this);
            PendingIntent open=PendingIntent.getActivity(this,AzanReceiver.ALERT,
                AzanActivity.intent(this,event,false),AzanReceiver.FLAGS);
            PendingIntent stop=PendingIntent.getBroadcast(this,AzanReceiver.ALERT,
                new Intent(this,AzanReceiver.class).setAction(AzanReceiver.STOP).putExtra("at",at),AzanReceiver.FLAGS);
            Notification.Builder b=AzanReceiver.builder(this)
                .setContentTitle(event.getString("name")+" · "+event.getString("clock"))
                .setContentText(PrayerWidget.label(this, "Azan · Tap for prayer screen", am?"አዛን · ለመክፈት ይንኩ":"Azan · Tap for prayer screen"))
                .setContentIntent(open).setOngoing(true).setDeleteIntent(stop)
                .addAction(android.R.drawable.ic_media_pause,PrayerWidget.label(this, "Stop Azan", am?"አቁም":"Stop Azan"),stop);
            if(event.optBoolean("popup") && AzanReceiver.fullScreen(this))b.setFullScreenIntent(open,true);
            startForeground(AzanReceiver.ALERT,b.build());
            player=new AzanPlayer(this);
            player.start(event,()->stopSelf(startId),()->{
                AzanReceiver.fallback(this,event);
                stopSelf(startId);
            });
        }catch(Exception e){stopSelf(startId);}
        return START_NOT_STICKY;
    }
    @Override public void onDestroy(){
        if(player!=null)player.close();
        current=0;
        unregisterReceiver(unplug);
        stopForeground(true);
        super.onDestroy();
    }
    @Override public IBinder onBind(Intent i){return null;}
}
