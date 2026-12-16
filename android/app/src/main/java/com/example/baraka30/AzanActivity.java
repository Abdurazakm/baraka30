package com.example.baraka30;

import android.app.*;
import android.animation.ValueAnimator;
import android.os.*;
import android.content.*;
import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.view.*;
import android.widget.*;
import org.json.JSONObject;

// A dedicated lock-screen surface has no link into private reading data.
public final class AzanActivity extends Activity {
    private final Handler handler=new Handler(Looper.getMainLooper());
    private long at;
    private boolean sample;
    private AzanPlayer player;
    private Skyline sky;
    private final Runnable monitor=new Runnable(){
        public void run(){
            if(at==0 || AzanService.current!=at){finish();return;}
            handler.postDelayed(this,500);
        }
    };
    static Intent intent(Context c,JSONObject event,boolean sample) {
        return new Intent(c,AzanActivity.class).putExtra("event",event.toString())
            .putExtra("sample",sample).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK|Intent.FLAG_ACTIVITY_CLEAR_TOP);
    }
    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        render(getIntent());
    }
    @Override protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        render(intent);
    }
    private int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
    private TextView title(String value,int size,int color,boolean bold) {
        TextView v=new TextView(this);
        v.setText(value);v.setTextSize(size);v.setTextColor(color);
        v.setGravity(Gravity.CENTER);v.setPadding(0,dp(4),0,dp(4));
        if(bold)v.setTypeface(Typeface.DEFAULT_BOLD);
        return v;
    }
    private void render(Intent intent) {
        handler.removeCallbacksAndMessages(null);
        if(player!=null){player.close();player=null;}
        try {
            JSONObject event=new JSONObject(intent.getStringExtra("event"));
            sample=intent.getBooleanExtra("sample",false);
            at=event.optLong("at");
            if(!sample && (at==0 || at!=AzanService.current)){finish();return;}
            if(Build.VERSION.SDK_INT>=27){setShowWhenLocked(!sample);setTurnScreenOn(!sample);}
            else if(!sample)getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED|
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON);
            boolean am=event.optBoolean("am");
            String key=event.getString("key");
            int top, middle;
            switch(key) {
                case "fajr": top=0xff172251; middle=0xff764473; break;
                case "dhuhr": top=0xff163e75; middle=0xff156887; break;
                case "asr": top=0xff1a405c; middle=0xff386568; break;
                case "maghrib": top=0xff432d5e; middle=0xff97494a; break;
                default: top=0xff0d193a; middle=0xff2c4079;
            }
            getWindow().setStatusBarColor(top);
            getWindow().setNavigationBarColor(0xff101e3b);
            ScrollView root=new ScrollView(this);
            root.setFillViewport(true);
            root.setBackground(new GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM,
                new int[]{top,middle,0xff101e3b}));
            root.setOnApplyWindowInsetsListener((v,in)->{
                v.setPadding(in.getSystemWindowInsetLeft(),in.getSystemWindowInsetTop(),
                    in.getSystemWindowInsetRight(),in.getSystemWindowInsetBottom());return in;
            });
            LinearLayout stack=new LinearLayout(this);
            stack.setOrientation(LinearLayout.VERTICAL);
            stack.setPadding(dp(26),dp(24),dp(26),dp(24));
            stack.setGravity(Gravity.CENTER);
            root.addView(stack);
            TextView brand=title("BARAKA",15,0xffffdfac,true);
            brand.setLetterSpacing(.22f);
            stack.addView(brand);
            if(sky!=null)sky.stopMotion();
            sky=new Skyline(this,key,event.optBoolean("reduced"));
            stack.addView(sky,new LinearLayout.LayoutParams(-1,dp(218)));
            stack.addView(title(sample?(PrayerWidget.label(this, "Azan preview", am?"የአዛን ሙከራ":"Azan preview")):
                (PrayerWidget.label(this, "Time for prayer", am?"የሰላት ሰዓት":"Time for prayer")),18,0xffe3eaff,false));
            stack.addView(title(event.getString("name"),44,Color.WHITE,true));
            if(!sample)stack.addView(title(event.getString("clock"),29,0xffffe0b6,false));
            String recording=event.optString("fajr".equals(key)?"fajr":"voice");
            String caller;
            switch(recording) {
                case "malmo": caller="Besim Azemi · Malmö"; break;
                case "madinah": caller=PrayerWidget.label(this,"Madinah · Al-Masjid an-Nabawi","Madinah · Al-Masjid an-Nabawi"); break;
                case "first": case "second": case "dawn": caller="Ahmed Khalaf"; break;
                default: caller=PrayerWidget.label(this, "Your recording", am?"የተመረጠ ድምፅ":"Your recording");
            }
            TextView voice=title(caller,16,0xffe3eaff,false);
            stack.addView(voice);
            Button stop=new Button(this);
            stop.setText(PrayerWidget.label(this, "Stop Azan", am?"አዛን አቁም":"Stop Azan"));
            stop.setAllCaps(false);
            stop.setTextSize(19);stop.setTextColor(0xff15203e);stop.setMinHeight(dp(62));
            GradientDrawable surface=new GradientDrawable();
            surface.setColor(0xffffdb9c);surface.setCornerRadius(dp(32));
            stop.setBackground(surface);
            stop.setOnClickListener(v->stopCall());
            LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(-1,-2);
            lp.setMargins(0,dp(28),0,dp(8));
            stack.addView(stop,lp);
            if(!sample){
                Button hide=new Button(this,null,android.R.attr.borderlessButtonStyle);
                hide.setText(PrayerWidget.label(this, "Keep playing in background", am?"ድምፁን ብቻ አቆይ":"Keep playing in background"));
                hide.setAllCaps(false);hide.setTextColor(Color.WHITE);
                hide.setOnClickListener(v->finish());
                stack.addView(hide);
            }
            setContentView(root);
            if(sample){
                player=new AzanPlayer(this);
                player.start(event,this::finish,()->{
                    voice.setText(PrayerWidget.label(this, "Check silent mode, Do Not Disturb, alarm volume and audio file.", am?"ድምፁን እና ፋይሉን ያረጋግጡ።":"Check silent mode, Do Not Disturb, alarm volume and audio file."));
                    stop.setText(PrayerWidget.label(this, "Close", am?"ዝጋ":"Close"));
                });
            }else handler.post(monitor);
        }catch(Exception e){finish();}
    }
    private void stopCall(){
        if(!sample && at==AzanService.current)stopService(new Intent(this,AzanService.class));
        if(player!=null)player.close();
        finish();
    }
    @Override protected void onResume(){
        super.onResume();
        if(sky!=null)sky.startMotion();
    }
    @Override protected void onPause(){
        if(sky!=null)sky.stopMotion();
        if(sample){if(player!=null)player.close();finish();}
        super.onPause();
    }
    @Override protected void onDestroy(){
        handler.removeCallbacksAndMessages(null);
        if(player!=null)player.close();
        super.onDestroy();
    }

    private static final class Skyline extends View {
        private final Paint p=new Paint(Paint.ANTI_ALIAS_FLAG);
        private final boolean day, reduced;
        private final String prayer;
        private final Path orb=new Path(), dome=new Path(), spire=new Path();
        private final Shader glow;
        private float phase=1;
        private ValueAnimator motion;
        Skyline(Context c,String key,boolean reduced){
            super(c);
            prayer=key;
            this.reduced=reduced;
            day="dhuhr".equals(key)||"asr".equals(key);
            orb.addCircle(0,0,19,Path.Direction.CW);
            if(!day && !"maghrib".equals(key)){
                Path cut=new Path();
                cut.addCircle(8,-6,18,Path.Direction.CW);
                orb.op(cut,Path.Op.DIFFERENCE);
            }
            glow=new RadialGradient(0,0,52,0x88ffd479,0x00fff6b4,Shader.TileMode.CLAMP);
            dome.moveTo(-27,47);dome.cubicTo(-32,16,-12,17,0,0);
            dome.cubicTo(12,17,32,16,27,47);dome.close();
            spire.moveTo(-4,-8);spire.lineTo(0,-24);spire.lineTo(4,-8);spire.close();
        }
        void startMotion(){
            if(reduced || (Build.VERSION.SDK_INT>=26 && !ValueAnimator.areAnimatorsEnabled()) ||
                getContext().getSystemService(PowerManager.class).isPowerSaveMode())return;
            stopMotion();
            motion=ValueAnimator.ofFloat(0,1);
            motion.setDuration(7200);
            motion.addUpdateListener(a->{phase=(float)a.getAnimatedValue();invalidate();});
            motion.start();
        }
        void stopMotion(){
            if(motion!=null){motion.cancel();motion=null;}
        }
        @Override protected void onDetachedFromWindow(){stopMotion();super.onDetachedFromWindow();}
        @Override protected void onDraw(Canvas c){
            float unit=Math.min(getWidth()/300f,getHeight()/210f);
            c.translate(getWidth()/2f,getHeight()/2f);c.scale(unit,unit);
            if(!day){
                for(int i=1;i<=40;i++){
                    p.setColor(Color.argb(120+(int)(68*Math.sin(phase*9+i)),255,255,255));
                    c.drawCircle((i*137%284)-142,(i*53%130)-80,i%4==0?1.3f:.7f,p);
                }
            }
            p.setStyle(Paint.Style.STROKE);p.setStrokeWidth(1);
            p.setColor(0x55ffdfaa);
            for(int r=74;r<=90;r+=8)c.drawCircle(0,0,r,p);
            p.setStyle(Paint.Style.FILL);
            float xOrb=0,yOrb=-43;
            if("fajr".equals(prayer)){xOrb=-31;yOrb=-31-9*phase;}
            if("asr".equals(prayer)){xOrb=19+11*phase;yOrb=-45+10*phase;}
            if("maghrib".equals(prayer)){xOrb=48+10*phase;yOrb=-18+17*phase;}
            c.save();
            c.translate(xOrb,yOrb);
            p.setShader(glow);
            c.drawCircle(0,0,51,p);p.setShader(null);
            p.setColor("maghrib".equals(prayer)?0xffffb76b:0xffffe6ae);
            c.drawPath(orb,p);
            c.restore();
            if(day || "maghrib".equals(prayer)){
                p.setColor(0x38ffffff);
                for(int j=0;j<3;j++){
                    float start=(j%2==0?-111:48)+phase*(13+5*j);
                    float h=-45+19*j;
                    c.drawRoundRect(start,h,start+38,h+5,3,3,p);
                    c.drawRoundRect(start+10,h-4,start+31,h+4,4,4,p);
                }
            }
            p.setColor(0xff102246);
            for(int sign:new int[]{-1,1}){
                float x=sign*46;
                c.drawRect(x-3,-9,x+3,57,p);
                c.drawRect(x-6,2,x+6,5,p);
                c.save();c.translate(x,0);c.drawPath(spire,p);c.restore();
                c.drawCircle(sign*31,38,13,p);
            }
            c.drawPath(dome,p);c.drawRect(-48,39,48,57,p);
            c.drawRect(-1,-10,1,4,p);c.drawCircle(0,-10,2,p);
            p.setColor(0xffffdd98);
            for(int i=-3;i<=3;i++)c.drawRoundRect(i*10-2,38,i*10+2,49,2,2,p);
        }
    }
}
