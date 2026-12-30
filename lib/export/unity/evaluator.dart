const evaluator = r'''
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
''';
