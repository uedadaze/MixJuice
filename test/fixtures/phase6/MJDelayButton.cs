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
public sealed class MJDelayButton : MonoBehaviour, IPointerDownHandler, IPointerUpHandler, ICancelHandler
{
    // BEGIN MODEL
    const int Background=0x172036;
    static readonly Clip[] Rows={
        new Clip("","press","","scaleX",0,60,null,108d,"easeOutQuad",0xFFFFFF),
        new Clip("","press","","scaleY",0,60,null,82d,"easeOutQuad",0xFFFFFF),
        new Clip("","press","","depth",0,60,null,100d,"easeOutQuad",0xFFFFFF),
        new Clip("","release","","scaleX",0,90,null,110d,"easeOutCubic",0xFFFFFF),
        new Clip("","release","","scaleY",0,90,null,110d,"easeOutCubic",0xFFFFFF),
        new Clip("","release","","scaleX",90,150,null,100d,"easeOutQuad",0xFFFFFF),
        new Clip("","release","","scaleY",90,150,null,100d,"easeOutQuad",0xFFFFFF),
        new Clip("","release","","depth",0,90,null,0d,"easeOutQuad",0xFFFFFF),
        new Clip("","cancel","","scaleX",0,90,null,100d,"easeOutQuad",0xFFFFFF),
        new Clip("","cancel","","scaleY",0,90,null,100d,"easeOutQuad",0xFFFFFF),
        new Clip("","cancel","","depth",0,90,null,0d,"easeOutQuad",0xFFFFFF),
        new Clip("","click","","flash",80,120,60d,0d,"linear",0xFFFFFF),
    };
    const int Fill=0xFFD166;
    const bool Ignore=false;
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
        public bool Effects {get;private set;}=true;
        int? pointer;
        readonly bool ignore;
        readonly Clip[] rows;
        public Model(bool ignoreRepeat=Ignore, params Clip[] custom)
        {
            ignore=ignoreRepeat;
            rows=custom.Length==0 ? Rows : custom;
        }
        public bool Down(double t,int id)
        {
            if(pointer.HasValue || (ignore && t<motion.End)) return false;
            if(t>=motion.End) motion.Clear();
            pointer=id;
            if(Effects) motion.Start(rows,"","press",null,"",t,Fill,Fill);
            return true;
        }
        public bool Up(double t,int id,bool inside)
        {
            if(pointer!=id) return false;
            pointer=null;
            if(Effects) motion.Start(rows,"",inside?"release":"cancel",inside?"click":null,"",t,Fill,Fill);
            return inside;
        }
        public void Cancel(double t) { if(pointer.HasValue) Up(t,pointer.Value,false); }
        public void Reset() { pointer=null; motion.Clear(); }
        public void Enable(bool value) { Effects=value; if(!value) motion.Clear(); }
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

    public Layer visual=new Layer();
    public TMP_Text label;
    public Image border, gloss, shadow;
    public UnityEvent onConfirmed=new UnityEvent();
    RectTransform hit;
    double End => model.motion.End;
    void StopEffects() => ResetVisual();
    public void ResetVisual() { model.Reset(); Refresh(Now); }
    public void CancelPress() { double t=Now; model.Cancel(t); Refresh(t); }
    public void OnCancel(BaseEventData e) => CancelPress();
    bool Contains(PointerEventData e)
    {
        Vector2 p;
        if(!RectTransformUtility.ScreenPointToLocalPointInRectangle(hit,e.position,e.pressEventCamera,out p)) return false;
        Rect r=hit.rect;
        return p.x>=r.xMin && p.x<r.xMax && p.y>r.yMin && p.y<=r.yMax;
    }
    public void OnPointerDown(PointerEventData e)
    {
        double t=Now;
        if(Active && e.button==PointerEventData.InputButton.Left && Contains(e) && model.Down(t,e.pointerId))
            Refresh(t);
    }
    public void OnPointerUp(PointerEventData e)
    {
        if(Active && e.button==PointerEventData.InputButton.Left) Release(Now,e.pointerId,Contains(e));
    }
    void Release(double t,int id,bool inside)
    {
        bool confirmed=model.Up(t,id,inside);
        Refresh(t);
        if(confirmed) onConfirmed.Invoke();
    }
    public void Confirm()
    {
        double t=Now;
        if(Active && model.Down(t,0)) Release(t,0,true);
    }

    void Bind()
    {
        hit=transform as RectTransform;
        Need(hit,"HitArea");
        var area=GetComponent<Image>();
        Need(area,"HitArea.Image");
        area.color=Color.clear;
        area.raycastTarget=true;
        hit.sizeDelta=new Vector2(176,64);
        visual.Bind("visual",true,true);
        Need(visual.body as Image,"visual.body (Image)");
        Inset(visual.body,0);
        Need(label,"label");
        Style(label,"決定",20,true);
        label.color=Rgb(0x182035);
        if(border) border.enabled=false;
        if(shadow) shadow.enabled=false;
        if(gloss) gloss.enabled=false;

    }
    void Draw(double t)
    {
        visual.Draw(model,"",t,Fill);

    }
}
}
