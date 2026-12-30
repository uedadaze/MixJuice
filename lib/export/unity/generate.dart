import '../../hud/settings.dart';
import 'definition.dart';
import 'models.dart';
import 'evaluator.dart';
import 'view.dart';
import 'setup.dart';

class UnityOutput {
  final String code, setup, summary;
  UnityOutput(this.code, this.setup, this.summary);
}

UnityOutput generate(Definition def, String name) {
  if (!validClass(name)) throw const FormatException('クラス名が不正です');
  final d = def.doc.design, h = d.hud;
  final a = h?.appearance ?? d.appearance;
  final info = summary(def);
  final code = """using System;
using System.Collections.Generic;
using System.Globalization;
using UnityEngine;
using UnityEngine.UI;
using UnityEngine.Events;
using UnityEngine.EventSystems;
using TMPro;

namespace MixJuice.Generated
{
public sealed class $name : MonoBehaviour${h == null ? ', IPointerDownHandler, IPointerUpHandler, ICancelHandler' : ''}
{
    // BEGIN MODEL
    const int Background=${rgb(a['background'])};
${clipTable(def)}
${h == null ? '    const int Fill=${rgb(a["fill"])};\n    const bool Ignore=${d.timeline.ignore};' : hudConstants(h)}
$evaluator
${h == null ? buttonModel : hudModel}
    // END MODEL
$commonView
${h == null ? buttonView : hudView}
${h == null ? buttonBindings(def) : hudBindings(def, h)}
}
}
""";
  return UnityOutput(code, guide(def, name, info), info);
}

String hudConstants(HudSettings h) {
  final p = h.hp, s = h.score, a = h.appearance;
  return """
    const int Maximum=${p['maxHp']}, InitialHp=${p['initialHp']}, LowPercent=${p['lowPercent']},
              Delay=${p['delayMs']}, Follow=${p['followMs']}, InitialScore=${s['initialScore']},
              Threshold=${s['threshold']}, CountMs=${s['countMs']}, PeakPercent=${s['peakPercent']},
              Rise=${s['riseMs']}, Settle=${s['settleMs']};
    const bool Snap=${p['recovery'] == 'snap'};
    static readonly bool Grouping=${s['grouping']};
    static readonly string Rounding="${s['rounding']}", FollowCurve="${p['followCurve']}", CountCurve="${s['countCurve']}";
    static readonly string[] Elements={${h.clips.where((c) => c.spec.enabled).map((c) => literal(c.element)).toSet().join(',')}};
    static int Paint(string id,bool low)
    {
        switch(id) {
            case "gauge": return low?${rgb(a['gauge']['danger'])}:${rgb(a['gauge']['front'])};
${elements.keys.where((e) => e != 'gauge').map((e) => '            case "$e": return ${rgb(a[e]["color"])};').join('\n')}
            default: throw new ArgumentException(id);
        }
    }""";
}

String image(String field, bool visible, dynamic color, [int opacity = 100]) =>
    visible
        ? '''        Need($field,"$field");
        $field.raycastTarget=false;
        $field.color=Rgb(${rgb(color)},$opacity);'''
        : '        if($field) $field.enabled=false;';

String buttonBindings(Definition def) {
  final a = def.doc.design.appearance;
  return """
    void Bind()
    {
        hit=transform as RectTransform;
        Need(hit,"HitArea");
        var area=GetComponent<Image>();
        Need(area,"HitArea.Image");
        area.color=Color.clear;
        area.raycastTarget=true;
        hit.sizeDelta=new Vector2(${a['width']},${a['height']});
        visual.Bind("visual",true,${def.glow('')});
        Need(visual.body as Image,"visual.body (Image)");
        Inset(visual.body,${a['borderWidth']});
        Need(label,"label");
        Style(label,"決定",20,true);
        label.color=Rgb(${rgb(a['text'])});
${image('border', a['borderWidth'] > 0, a['borderColor'])}
${image('shadow', a['shadow'], a['shadowColor'], a['shadowOpacity'])}
${image('gloss', a['gloss'], '#FFFFFF', a['glossOpacity'])}
${a['gloss'] ? '        Inset(gloss,${a["borderWidth"]});\n        gloss.rectTransform.anchorMin=new Vector2(0,1-${a["glossHeight"]}/100f);' : ''}
    }
    void Draw(double t)
    {
        visual.Draw(model,"",t,Fill);
${a['shadow'] ? '''        double factor=1-model.motion.Value("","depth",t)/100*(1-${a['shadowRestPercent']}/100d);
        shadow.rectTransform.anchoredPosition=new Vector2((float)(${a['shadowX']}*factor),(float)(${-(a['shadowY'] as int)}*factor));''' : ''}
    }""";
}

bool showLow(HudSettings h) => ['gauge', 'hpLabel', 'hpValue']
    .any((k) => h.appearance[k]['visible'] as bool);

String hudBindings(Definition def, HudSettings h) {
  final a = h.appearance, p = a['panel'], g = a['gauge'];
  final bind = StringBuffer(), draw = StringBuffer();
  for (final id in elements.keys) {
    final v = a[id];
    bind.writeln('        $id.Bind("$id",${v["visible"]},${def.glow(id)});');
    if (!v['visible']) continue;
    draw.writeln(
        '        $id.Draw(model,"$id",t,Paint("$id",model.Low)${id == "scoreValue" ? ",model.Peak(t)/100" : ""});');
    if (id == 'panel') {
      bind.writeln(
          '        Need(panel.body as Image,"panel.body (Image)");\n        Inset(panel.body,${p["borderWidth"]});');
    } else if (id == 'gauge') {
      bind.writeln('''        front=gauge.body as Image;
        GaugeLayer(front,"gauge.body");
        GaugeLayer(back,"back");
${image("empty", true, g["empty"])}
        back.color=Rgb(${rgb(g["back"])});''');
      draw.writeln(
          '''        front.fillAmount=(float)((double)CurrentHp/Maximum);
        back.fillAmount=(float)(model.Back(t)/Maximum);''');
    } else {
      final prefix = id.endsWith('Value')
          ? '${id.startsWith("hp") ? "hp" : "score"}Text='
          : '';
      bind.writeln(
          '        $prefix$id.Label("$id",${literal(v["text"] ?? "")},${v["size"]},${v["bold"] ?? false});');
    }
  }
  return """
    void Bind()
    {
$bind
${image('border', p['visible'] && p['borderWidth'] > 0, p['borderColor'])}
${showLow(h) ? '''        Need(lowHp,"lowHp");
        Style(lowHp,"低HP",14,true);
        lowHp.color=Color.white;''' : '        if(lowHp) lowHp.enabled=false;'}
    }
    void Draw(double t)
    {
$draw
        if(hpText) hpText.text=CurrentHp+" / "+Maximum;
        if(scoreText) scoreText.text=model.Text(t);
        if(lowHp) lowHp.enabled=${showLow(h)} && model.Low;
    }""";
}
