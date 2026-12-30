const commonView = r'''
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
''';

const buttonView = r'''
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
''';

const hudView = r'''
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
''';
