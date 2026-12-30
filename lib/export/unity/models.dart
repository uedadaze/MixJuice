const buttonModel = r'''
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
''';

const hudModel = r'''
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
''';
