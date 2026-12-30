using System;
using UnityEngine;
using UnityEngine.UI;
using UnityEngine.EventSystems;
using TMPro;
using B = MixJuice.Generated.MJDelayButton;
using H = MixJuice.Generated.MJAfterglowHud;

// Attach only to an empty test object in a disposable scene.
public sealed class Phase6Play : MonoBehaviour
{
    void Start() => Run();
    static GameObject Child(Transform parent,string name)
    {
        var go=new GameObject(name,typeof(RectTransform));
        go.transform.SetParent(parent,false);
        return go;
    }
    static T Add<T>(Transform parent) where T:Component
        => Child(parent,typeof(T).Name).AddComponent<T>();
    static void Layer(H.Layer layer,Transform root,bool text,bool flash=false)
    {
        layer.group=Add<CanvasGroup>(root);
        var g=layer.group.transform;
        if(text) layer.body=Add<TextMeshProUGUI>(g);
        else layer.body=Add<Image>(g);
        if(flash) layer.flash=Add<Image>(g);
    }
    static void Check(bool ok,string label)
    {
        if(!ok) throw new Exception("Phase 6 Play "+label);
    }
    public static void Run()
    {
        Check(Application.isPlaying,"Play Mode required");
        var root=Child(null,"Phase6Play");
        var white=Sprite.Create(Texture2D.whiteTexture,new Rect(0,0,1,1),Vector2.one*.5f);
        try {
            var canvas=root.AddComponent<Canvas>();
            canvas.renderMode=RenderMode.ScreenSpaceOverlay;
            var hit=Child(root.transform,"HitArea");
            hit.SetActive(false);
            hit.AddComponent<Image>();
            var b=hit.AddComponent<B>();
            b.visual.group=Add<CanvasGroup>(hit.transform);
            var visual=b.visual.group.transform;
            b.visual.body=Add<Image>(visual);
            b.label=Add<TextMeshProUGUI>(visual);
            b.visual.flash=Add<Image>(visual);
            int calls=0;
            b.onConfirmed.AddListener(()=>calls++);
            hit.SetActive(true);
            Canvas.ForceUpdateCanvases();
            var center=RectTransformUtility.WorldToScreenPoint(null,hit.transform.position);
            var e=new PointerEventData(EventSystem.current){position=center,pointerId=1};
            b.OnPointerDown(e);
            b.Confirm();
            e.pointerId=2; b.OnPointerUp(e);
            e.pointerId=1; e.position=center+Vector2.right*100; b.OnPointerUp(e);
            Check(calls==0,"outside / second pointer");
            b.OnPointerDown(e);
            e.position=center; b.OnPointerUp(e);
            Check(calls==0,"outside down");
            b.OnPointerDown(e); e.position=center+Vector2.right*120;
            e.position=center; b.OnPointerUp(e); b.OnPointerUp(e);
            Check(calls==1,"return");
            b.OnPointerDown(e); hit.SetActive(false); hit.SetActive(true); b.OnPointerUp(e);
            Check(calls==1,"stale pointer");
            b.SetEffectsEnabled(false);
            b.onConfirmed.AddListener(()=>hit.SetActive(false));
            b.Confirm();
            Check(calls==2 && !hit.activeSelf,"callback disable");

            var obj=Child(root.transform,"HUD");
            obj.SetActive(false);
            var h=obj.AddComponent<H>();
            Layer(h.panel,obj.transform,false);
            Layer(h.hpLabel,obj.transform,true);
            Layer(h.hpValue,obj.transform,true);
            Layer(h.scoreLabel,obj.transform,true);
            Layer(h.scoreValue,obj.transform,true,true);
            Layer(h.gauge,obj.transform,false,true);
            h.lowHp=Add<TextMeshProUGUI>(obj.transform);
            h.empty=Add<Image>(h.gauge.group.transform);
            h.back=Add<Image>(h.gauge.group.transform);
            h.back.sprite=((Image)h.gauge.body).sprite=white;
            obj.SetActive(true);
            for(int i=0;i<3;i++) h.ChangeHp(-20);
            for(int i=0;i<3;i++) h.ChangeHp(10);
            for(int i=0;i<10;i++) h.AddScore(100);
            Check(h.enabled && h.CurrentHp==70 && h.TargetScore==1000,"HUD inputs");
            obj.SetActive(false); h.SetHp(20); obj.SetActive(true);
            Check(h.lowHp.enabled && Mathf.Approximately(h.back.fillAmount,.2f),"low");
            Check(((TMP_Text)h.scoreValue.body).text=="1,000","converged");
            h.AddScore(-100); h.ResetHud();
            Check(h.CurrentHp==100 && h.TargetScore==0 && !h.lowHp.enabled,"reset");
            Debug.Log("Phase 6 Play OK font="+b.label.font.name);
        } finally {
            Destroy(root);
            Destroy(white);
        }
    }
}
