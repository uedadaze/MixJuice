using System;
using System.Collections.Generic;
using System.Globalization;
using UnityEngine;
using UnityEngine.UI;
using UnityEngine.Events;
using UnityEngine.EventSystems;
using TMPro;

namespace MixJuice.Generated
{
public sealed class MJAfterglowHud : MonoBehaviour
{
    // BEGIN MODEL
    const int Background=0x172036;
    static readonly Clip[] Rows={
        new Clip("hp","crossDown","gauge","flash",0,120,60d,0d,"linear",0xFFFFFF),
        new Clip("score","crossUp","scoreValue","flash",0,120,60d,0d,"linear",0xFFD700),
    };
    const int Maximum=100, InitialHp=100, LowPercent=30,
              Delay=200, Follow=400, InitialScore=0,
              Threshold=1000, CountMs=300, PeakPercent=120,
              Rise=60, Settle=140;
    const bool Snap=true;
    static readonly bool Grouping=true;
    static readonly string Rounding="nearest", FollowCurve="linear", CountCurve="linear";
    static readonly string[] Elements={"gauge","scoreValue"};
    static int Paint(string id,bool low)
    {
        switch(id) {
            case "gauge": return low?0xFF5C70:0x46D6A2;
            case "panel": return 0x25334A;
            case "hpLabel": return 0xFFFFFF;
            case "scoreLabel": return 0xFFFFFF;
            case "hpValue": return 0xFFFFFF;
            case "scoreValue": return 0xFFFFFF;
            default: throw new ArgumentException(id);
        }
    }
    public struct Clip
    {
        public string source, trigger, element, key, curve;
        public double start, duration;
        public double? from, to;
        public int color;
        public Clip(string s, string e, string id, string k, double t, double d,
                    double? a, double? b, string easing, int rgb)
        {
            source=s; trigger=e; element=id; key=k; start=t; duration=d;
            from=a; to=b; curve=easing; color=rgb;
        }
    }

    static double Ease(string curve, double u)
    {
        double t=u-1;
        switch (curve) {
            case "linear": return u;
            case "easeOutQuad": return 1-t*t;
            case "easeOutCubic": return 1+t*t*t;
            case "easeOutBack": return 1+2.70158*t*t*t+1.70158*t*t;
            default: throw new ArgumentException(curve);
        }
    }

    struct Tween
    {
        public double start, end, from, to;
        string curve;
        public int color;
        public Tween(double a, double b, double t=0, double duration=0,
                     string easing="easeOutQuad", int rgb=0xffffff)
        {
            start=t; end=t+duration; from=a; to=b; curve=easing; color=rgb;
        }
        public double At(double t, string key="")
        {
            if (t>=end) return to;
            if (t<=start) return from;
            double u=Ease(curve,(t-start)/(end-start));
            if (key=="fill") {
                int rgb=0;
                for (int i=0;i<24;i+=8) {
                    int a=((int)from>>i)&255, b=((int)to>>i)&255;
                    rgb |= Math.Min(255,Math.Max(0,(int)Math.Floor(a+(b-a)*u+0.5)))<<i;
                }
                return rgb;
            }
            double v=from+(to-from)*u;
            switch (key) {
                case "scaleX": case "scaleY": return Math.Max(0,v);
                case "opacity": case "flash": case "depth": return Math.Max(0,Math.Min(100,v));
                default: return v;
            }
        }
    }

    static readonly string[] Keys={"scaleX","scaleY","x","y","rotation","opacity","fill","flash","depth"};
    static double Base(string key,int fill)
    {
        switch(key) {
            case "scaleX": case "scaleY": case "opacity": return 100;
            case "fill": return fill;
            default: return 0;
        }
    }
    sealed class Track
    {
        readonly List<Tween> parts=new List<Tween>();
        public double End => parts[parts.Count-1].end;
        public Track(string key,double now,double initial,int rgb,double idle,
                     SortedDictionary<double,Clip> rows,bool press)
        {
            parts.Add(new Tween(initial,initial,now,0,"linear",rgb));
            foreach (Clip c in rows.Values) {
                double t=now+c.start;
                parts.Add(new Tween(c.from ?? Value(key,t),c.to ?? idle,t,c.duration,c.curve,c.color));
            }
            Tween last=parts[parts.Count-1];
            if ((!press || rows.Count==0) && last.to!=idle)
                parts.Add(new Tween(last.to,idle,last.end,90,"easeOutQuad",last.color));
        }
        Tween Part(double t)
        {
            for(int i=parts.Count-1;i>0;i--) if(t>=parts[i].start) return parts[i];
            return parts[0];
        }
        public double Value(string key,double t) => Part(t).At(t,key);
        public int Color(double t) => Part(t).color;
    }

    public sealed class Motion
    {
        readonly Dictionary<string,Track> tracks=new Dictionary<string,Track>();
        public double End {get; private set;}
        public void Clear() { tracks.Clear(); End=0; }
        Track Find(string id,string key,double t)
        {
            Track track;
            if (!tracks.TryGetValue(id+"."+key,out track)) return null;
            return id!="" && t>=track.End ? null : track;
        }
        public double Value(string id,string key,double t,int fill=0)
            => Find(id,key,t)?.Value(key,t) ?? Base(key,fill);
        public int Color(string id,double t) => Find(id,"flash",t)?.Color(t) ?? 0xffffff;

        public void Start(Clip[] clips,string source,string first,string second,string id,
                          double t,int oldFill,int fill)
        {
            foreach(string key in Keys) {
                var winners=new SortedDictionary<double,Clip>();
                foreach(string e in new[]{first,second})
                    foreach(Clip c in clips)
                        if(c.source==source && c.trigger==e && c.element==id && c.key==key)
                            winners[c.start]=c;
                if(id!="" && winners.Count==0) continue;
                tracks[id+"."+key]=new Track(key,t,Value(id,key,t,oldFill),Color(id,t),
                                            Base(key,fill),winners,first=="press");
            }
            End=0;
            foreach(var track in tracks.Values) End=Math.Max(End,track.End);
        }
    }

    public sealed class Model
    {
        public readonly Motion motion=new Motion();
        public int Hp {get;private set;}
        public int Score {get;private set;}
        public bool Low => Hp*100<=Maximum*LowPercent;
        public bool Effects {get;private set;}=true;
        public string[] Last {get;private set;}
        Tween back,count,rise,settle;
        readonly bool snap;
        public Model(bool snapRecovery=Snap) { snap=snapRecovery; Reset(); }
        public double End => Math.Max(motion.End,Math.Max(back.end,Math.Max(count.end,settle.end)));
        public double Back(double t) => Math.Max(Hp,Math.Min(Maximum,back.At(t)));
        public double Display(double t) => count.At(t);
        public double Peak(double t) => t<settle.start ? rise.At(t) : settle.At(t);
        public string Text(double t)
        {
            double n=Display(t);
            double rounded=Rounding=="ceil" ? Math.Ceiling(n) :
                           Rounding=="floor" ? Math.Floor(n) : Math.Round(n,MidpointRounding.AwayFromZero);
            return ((long)rounded).ToString(Grouping?"N0":"D",CultureInfo.InvariantCulture);
        }
        public void Reset() { Hp=InitialHp; Score=InitialScore; Converge(); }
        public void Enable(bool value) { Effects=value; if(!value) Converge(); }
        public void Converge()
        {
            back=new Tween(Hp,Hp); count=new Tween(Score,Score);
            rise=settle=new Tween(100,100);
            motion.Clear(); Last=Array.Empty<string>();
        }
        public void Apply(double t,bool health,int value,bool absolute=false,bool active=true)
        {
            Last=Array.Empty<string>();
            int old=health?Hp:Score;
            int next=(int)Math.Max(0L,Math.Min(health?Maximum:999999999,absolute?value:(long)old+value));
            if(next==old) return;
            bool up=next>old, low=Low, high=health?!low:Score>=Threshold;
            if(health) {
                double from=Back(t);
                Hp=next;
                if(up) from=Math.Max(from,Hp);
                back=up && (snap || from==Hp) ? new Tween(Hp,Hp)
                    : new Tween(from,Hp,t+(up?0:Delay),Follow,FollowCurve);
            } else {
                double current=Peak(t);
                Score=next;
                count=new Tween(Display(t),Score,t,CountMs,CountCurve);
                rise=new Tween(current,up?PeakPercent:current,t,up?Rise:0,"easeOutCubic");
                settle=new Tween(rise.to,100,rise.end,Settle);
            }
            if(!active) { Converge(); return; }
            bool after=health?!Low:Score>=Threshold;
            string source=health?"hp":"score", first=up?"increase":"decrease";
            string second=after==high?null:after?"crossUp":"crossDown";
            if(!Effects) Converge();
            Last=second==null ? new[]{source+"."+first} : new[]{source+"."+first,source+"."+second};
            if(Effects)
                foreach(string id in Elements)
                    motion.Start(Rows,source,first,second,id,t,Paint(id,low),Paint(id,Low));
        }
    }

    // END MODEL
    [Serializable]
    public sealed class Layer
    {
        public CanvasGroup group;
        public Graphic body;
        public Image flash;
        RectTransform rect;
        Vector2 origin;
        Vector3 scale;
        Quaternion rotation;

        public void Bind(string id,bool visible,bool glow)
        {
            if(!visible) {
                if(group) group.gameObject.SetActive(false);
                if(body) body.enabled=false;
                if(flash) flash.enabled=false;
                return;
            }
            Need(group,id+".group");
            Need(body,id+".body");
            if(glow) Need(flash,id+".flash");
            if(flash) flash.raycastTarget=false;
            body.raycastTarget=false;
            rect=(RectTransform)group.transform;
            origin=rect.anchoredPosition; scale=rect.localScale; rotation=rect.localRotation;
        }
        public void Draw(Model model,string id,double t,int fill,double multiplier=1)
        {
            if(!rect) return;
            Motion m=model.motion;
            rect.anchoredPosition=origin+new Vector2((float)m.Value(id,"x",t),-(float)m.Value(id,"y",t));
            rect.localRotation=rotation*Quaternion.Euler(0,0,-(float)m.Value(id,"rotation",t));
            rect.localScale=new Vector3((float)(scale.x*multiplier*m.Value(id,"scaleX",t)/100),
                                       (float)(scale.y*multiplier*m.Value(id,"scaleY",t)/100),scale.z);
            group.alpha=(float)(m.Value(id,"opacity",t)/100);
            body.color=Rgb((int)m.Value(id,"fill",t,fill));
            if(flash) flash.color=Rgb(m.Color(id,t),m.Value(id,"flash",t));
        }
        public TMP_Text Label(string field,string value,int size,bool bold)
        {
            var label=body as TMP_Text;
            Need(label,field+".body (TMP_Text)");
            Style(label,value,size,bold);
            return label;
        }
    }

    static Color32 Rgb(int n,double alpha=100)
        => new Color32((byte)(n>>16),(byte)(n>>8),(byte)n,(byte)Math.Round(alpha*255/100,MidpointRounding.AwayFromZero));
    static void Need(UnityEngine.Object item,string field)
    {
        if(!item) throw new InvalidOperationException("Inspector を確認してください "+field);
    }
    static void Style(TMP_Text label,string value,int size,bool bold)
    {
        label.richText=false; label.raycastTarget=false; label.fontSize=size;
        label.fontStyle=bold?FontStyles.Bold:FontStyles.Normal;
        label.text=value;
    }
    static void Inset(Graphic item,int width)
    {
        var r=item.rectTransform;
        r.anchorMin=Vector2.zero; r.anchorMax=Vector2.one;
        r.offsetMin=Vector2.one*width; r.offsetMax=-r.offsetMin;
    }
    public Image background;
    readonly Model model=new Model();
    static double Now => Time.unscaledTimeAsDouble*1000d;
    bool ready, running, paused, unfocused;
    bool Active => ready && isActiveAndEnabled && !paused && !unfocused;
    void Awake()
    {
        try {
            if(background) { background.color=Rgb(Background); background.raycastTarget=false; }
            Bind();
            ready=true;
        } catch(Exception e) { Debug.LogError(e.Message,this); enabled=false; }
    }
    void Refresh(double t)
    {
        if(!ready) return;
        Draw(t);
        running=t<End;
    }
    void Update() { if(running && Active) Refresh(Now); }
    void OnEnable() { Refresh(Now); }
    void OnDisable() { StopEffects(); }
    void OnApplicationFocus(bool focus) { unfocused=!focus; if(!focus) StopEffects(); }
    void OnApplicationPause(bool pause) { paused=pause; if(pause) StopEffects(); }
    public void SetEffectsEnabled(bool enabled) { model.Enable(enabled); Refresh(Now); }

    public Layer panel=new Layer(), gauge=new Layer(), hpLabel=new Layer(), hpValue=new Layer(),
                 scoreLabel=new Layer(), scoreValue=new Layer();
    public TMP_Text lowHp;
    public Image border, empty, back;
    Image front;
    TMP_Text hpText, scoreText;
    public int CurrentHp => model.Hp;
    public int MaxHp => Maximum;
    public int TargetScore => model.Score;
    double End => model.End;
    void StopEffects() { model.Converge(); Refresh(Now); }
    void Change(bool health,int n,bool absolute)
    {
        double t=Now;
        model.Apply(t,health,n,absolute,Active);
        if(Active) Refresh(t);
    }
    public void SetHp(int value) => Change(true,value,true);
    public void ChangeHp(int delta) => Change(true,delta,false);
    public void SetScore(int value) => Change(false,value,true);
    public void AddScore(int delta) => Change(false,delta,false);
    public void ResetHud() { model.Reset(); Refresh(Now); }
    static void GaugeLayer(Image layer,string field)
    {
        Need(layer,field);
        layer.raycastTarget=false;
        layer.type=Image.Type.Filled;
        layer.fillMethod=Image.FillMethod.Horizontal;
        layer.fillOrigin=(int)Image.OriginHorizontal.Left;
        Need(layer.sprite,field+".sprite");
    }

    void Bind()
    {
        panel.Bind("panel",true,false);
        Need(panel.body as Image,"panel.body (Image)");
        Inset(panel.body,0);
        hpLabel.Bind("hpLabel",true,false);
        hpLabel.Label("hpLabel","HP",14,false);
        scoreLabel.Bind("scoreLabel",true,false);
        scoreLabel.Label("scoreLabel","SCORE",14,false);
        gauge.Bind("gauge",true,true);
        front=gauge.body as Image;
        GaugeLayer(front,"gauge.body");
        GaugeLayer(back,"back");
        Need(empty,"empty");
        empty.raycastTarget=false;
        empty.color=Rgb(0x101827,100);
        back.color=Rgb(0xFFB347);
        hpValue.Bind("hpValue",true,false);
        hpText=hpValue.Label("hpValue","",16,true);
        scoreValue.Bind("scoreValue",true,true);
        scoreText=scoreValue.Label("scoreValue","",28,true);

        if(border) border.enabled=false;
        Need(lowHp,"lowHp");
        Style(lowHp,"低HP",14,true);
        lowHp.color=Color.white;
    }
    void Draw(double t)
    {
        panel.Draw(model,"panel",t,Paint("panel",model.Low));
        hpLabel.Draw(model,"hpLabel",t,Paint("hpLabel",model.Low));
        scoreLabel.Draw(model,"scoreLabel",t,Paint("scoreLabel",model.Low));
        gauge.Draw(model,"gauge",t,Paint("gauge",model.Low));
        front.fillAmount=(float)((double)CurrentHp/Maximum);
        back.fillAmount=(float)(model.Back(t)/Maximum);
        hpValue.Draw(model,"hpValue",t,Paint("hpValue",model.Low));
        scoreValue.Draw(model,"scoreValue",t,Paint("scoreValue",model.Low),model.Peak(t)/100);

        if(hpText) hpText.text=CurrentHp+" / "+Maximum;
        if(scoreText) scoreText.text=model.Text(t);
        if(lowHp) lowHp.enabled=true && model.Low;
    }
}
}
