using System;
using System.Globalization;
using B = MixJuice.Generated.MJDelayButton;
using H = MixJuice.Generated.MJAfterglowHud;

public static class Phase6Checks
{
    static double error;
    static void Check(bool ok,string label)
    {
        if(!ok) throw new Exception("Phase 6 "+label);
    }
    static void Near(double actual,double expected)
    {
        error=Math.Max(error,Math.Abs(actual-expected));
        Check(error<=0.0001,actual+" != "+expected);
    }
    static H.Model h;
    static void Row(int t,string input,int hp,double back,int score,double count,string text,double peak,string events)
    {
        string fired="";
        if(input!="") {
            var parts=input.Split(' ');
            h.Apply(t,parts[0]=="hp",int.Parse(parts[1],CultureInfo.InvariantCulture));
            fired=string.Join(",",h.Last);
        }
        Check(h.Hp==hp && h.Score==score && h.Text(t)==text && fired==events,"HUD "+t+" "+input);
        Near(h.Back(t),back);
        Near(h.Display(t),count);
        Near(h.Peak(t),peak);
    }

    public static void Run()
    {
        error=0;
        foreach(bool inside in new[]{true,false}) {
            var b=new B.Model();
            Check(b.Down(0,1) && !b.Down(1,2) && !b.Up(5,2,true),"second pointer");
            Check(b.Up(300,1,inside)==inside && !b.Up(300,1,true),"release");
            foreach(int t in new[]{79,80,140,200})
                Near(b.motion.Value("","flash",300+t),inside?(t==80?60:t==140?30:0):0);
            Near(b.motion.Value("","scaleX",390),inside?110:100);
            Near(b.motion.Value("","scaleY",390),inside?110:100);
            Near(b.motion.End,inside?540:390);
            Near(b.motion.Value("","scaleY",540),100);
        }
        foreach(bool ignore in new[]{true,false}) {
            var b=new B.Model(ignore);
            b.Down(0,1);
            Check(b.Up(10,1,true) && b.Down(11,1)!=ignore,"short / retrigger");
            b.Reset(); b.Down(20,1); b.Reset();
            Check(!b.Up(30,1,true),"disable");
            b.Down(40,1); b.Cancel(42);
            Check(!b.Up(43,1,true),"cancel");
            b.Enable(false);
            Check(b.Down(44,1) && b.Up(44,1,true),"effects off");
            Near(b.motion.End,0);
        }
        var edge=new B.Model(false,
            new B.Clip("","click","","x",0,0,null,4,"linear",0),
            new B.Clip("","release","","x",0,0,null,8,"linear",0),
            new B.Clip("","click","","x",1,0,null,6,"linear",0),
            new B.Clip("","click","","x",1,0,null,7,"linear",0),
            new B.Clip("","click","","x",2,4998,null,20,"easeOutBack",0));
        edge.Down(0,1); edge.Up(0,1,true);
        Near(edge.motion.Value("","x",0),4);
        Near(edge.motion.Value("","x",1),7);
        Check(edge.motion.Value("","x",3500)>20,"Back");
        Near(edge.motion.Value("","x",5000),20);
        Near(edge.motion.Value("","x",5090),0);
        Near(edge.motion.End,5090);
        h=new H.Model(false);
        for(int i=0;i<3;i++) h.Apply(i*50,true,-20);
        Near(h.motion.Value("gauge","flash",100),0);
        Near(h.Back(400),85);
        for(int i=0;i<3;i++) h.Apply(400,true,10);
        Near(h.Back(400),85); Near(h.Back(600),77.5); Near(h.Back(800),70);
        h.Apply(900,false,int.MaxValue);
        h.Apply(910,false,int.MaxValue);
        Check(h.Score==999999999 && h.Last.Length==0,"overflow");
        h.Apply(950,false,-100); h.Enable(false);
        Near(h.Display(950),999999899);
        h.Reset(); Near(h.Display(1000),0);
        h=new H.Model();
        Row(0,"hp -20",80,100,0,0,"0",100,"hp.decrease");
        Row(50,"hp -20",60,100,0,0,"0",100,"hp.decrease");
        Row(100,"hp -20",40,100,0,0,"0",100,"hp.decrease");
        Row(200,"",40,100,0,0,"0",100,"");
        Row(250,"",40,100,0,0,"0",100,"");
        Row(300,"",40,100,0,0,"0",100,"");
        Row(400,"hp +10",50,50,0,0,"0",100,"hp.increase");
        Row(400,"hp +10",60,60,0,0,"0",100,"hp.increase");
        Row(400,"hp +10",70,70,0,0,"0",100,"hp.increase");
        Row(450,"",70,70,0,0,"0",100,"");
        Row(500,"",70,70,0,0,"0",100,"");
        Row(600,"",70,70,0,0,"0",100,"");
        Row(650,"",70,70,0,0,"0",100,"");
        Row(700,"",70,70,0,0,"0",100,"");
        Row(800,"",70,70,0,0,"0",100,"");
        h=new H.Model();
        Row(0,"score +100",100,100,100,0,"0",100,"score.increase");
        Row(50,"score +100",100,100,200,16.666667,"17",119.907407,"score.increase");
        Row(100,"score +100",100,100,300,47.222222,"47",119.999571,"score.increase");
        Row(150,"score +100",100,100,400,89.351852,"89",119.999998,"score.increase");
        Row(200,"score +100",100,100,500,141.126543,"141",120,"score.increase");
        Row(250,"score +100",100,100,600,200.938786,"201",120,"score.increase");
        Row(300,"score +100",100,100,700,267.448988,"267",120,"score.increase");
        Row(350,"score +100",100,100,800,339.540824,"340",120,"score.increase");
        Row(400,"score +100",100,100,900,416.28402,"416",120,"score.increase");
        Row(450,"score +100",100,100,1000,496.90335,"497",120,"score.increase,score.crossUp");
        Row(500,"",100,100,1000,580.752791,"581",120,"");
        Row(550,"",100,100,1000,664.602233,"665",110.204082,"");
        Row(600,"",100,100,1000,748.451675,"748",102.55102,"");
        Row(650,"",100,100,1000,832.301117,"832",100,"");
        Row(700,"",100,100,1000,916.150558,"916",100,"");
        Row(750,"",100,100,1000,1000,"1,000",100,"");
        h=new H.Model();
        Row(0,"hp -20",80,100,0,0,"0",100,"hp.decrease");
        Row(100,"hp -20",60,100,0,0,"0",100,"hp.decrease");
        Row(200,"hp -20",40,100,0,0,"0",100,"hp.decrease");
        Row(300,"hp -20",20,100,0,0,"0",100,"hp.decrease,hp.crossDown");
        Row(400,"hp +10",30,30,0,0,"0",100,"hp.increase");
        Row(500,"hp +10",40,40,0,0,"0",100,"hp.increase,hp.crossUp");
        Row(600,"",40,40,0,0,"0",100,"");
        Row(700,"",40,40,0,0,"0",100,"");
        Row(800,"",40,40,0,0,"0",100,"");
        Row(900,"",40,40,0,0,"0",100,"");
#if UNITY_5_3_OR_NEWER
        UnityEngine.Debug.Log("Phase 6 OK max error "+error.ToString("R",CultureInfo.InvariantCulture));
#else
        Console.WriteLine("Phase 6 OK max error "+error.ToString("R",CultureInfo.InvariantCulture));
#endif
    }
#if !UNITY_5_3_OR_NEWER
    public static void Main() { CultureInfo.CurrentCulture=new CultureInfo("de-DE"); Run(); }
#endif
}
