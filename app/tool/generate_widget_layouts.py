#!/usr/bin/env python3
"""توليد تخطيطات ودجتات هامش المصحف ونسخ عائلات خطوطها.

التصميم من صور حازم الأربع: بطاقة بيضاء بصورة مسجد حقيقية
ووقت كبير وعدّ واضح، ودجت داكنة بوقت بطل وحبة حمراء وصف
مواقيت، ذكر دائرية منقطة وتاريخ بحبة حمراء، ودائرية زجاجية
بيوم الأسبوع بخط رقعة كبير. كل ودجت مفهومة أول نظرة: بطل
واحد كبير وسطر أو سطران، بلا كثافة ولا ميل ولا زخارف.
عناصر RemoteViews المدعومة فقط (يحرسها اختبار القائمة
البيضاء)، ونسخة لكل عائلة خط لأن setTextAppearance انعكاساً
ينهار في عملية المشغّل.
"""
import os, re

LAYOUT = os.path.join(os.path.dirname(__file__), '..', 'android/app/src/main/res/layout')
FAMILY_IDS = {'widget_title','widget_primary','widget_secondary','widget_tertiary',
 'widget_footer','widget_action','widget_dense_1','widget_dense_2','widget_wird_streak',
 *[f'widget_wird_day_{i}' for i in range(1,8)],
 *[f'widget_prayer_name_{i}' for i in range(1,7)],
 *[f'widget_prayer_time_{i}' for i in range(1,7)]}
PLEX='@font/ibm_plex_sans_arabic_bold'; AMIRI='@font/amiri_bold'; RUQAA='@font/aref_ruqaa'
CAIRO='@font/cairo_extrabold'; TAJAWAL='@font/tajawal_bold'

def tv(id_, size, color, gravity='start', width='match_parent', weight=None,
       lines=1, bg=None, pad=None, margin_top=None, margin_start=None,
       font=PLEX, text=None, visibility=None, min_height=None, line_spacing=None):
    a=[f'android:id="@+id/{id_}"', f'android:fontFamily="{font}"',
       f'android:layout_width="{width}"', 'android:layout_height="wrap_content"']
    if weight: a.append(f'android:layout_weight="{weight}"')
    if margin_top is not None: a.append(f'android:layout_marginTop="{margin_top}dp"')
    if margin_start is not None: a.append(f'android:layout_marginStart="{margin_start}dp"')
    if bg: a.append(f'android:background="{bg}"')
    if id_ not in ('widget_app_name','widget_weekday'):
        a.append('android:ellipsize="end"')
    a.append(f'android:gravity="{gravity}"')
    if line_spacing: a += ['android:includeFontPadding="true"',
                           f'android:lineSpacingMultiplier="{line_spacing}"']
    a.append(f'android:maxLines="{lines}"')
    if min_height: a.append(f'android:minHeight="{min_height}dp"')
    if pad:
        pl,pt,pr,pb=pad
        a += [f'android:paddingLeft="{pl}dp"',f'android:paddingTop="{pt}dp"',
              f'android:paddingRight="{pr}dp"',f'android:paddingBottom="{pb}dp"']
    if text: a.append(f'android:text="{text}"')
    a += [f'android:textColor="{color}"', f'android:textSize="{size}sp"',
          'android:textStyle="bold"']
    if visibility: a.append(f'android:visibility="{visibility}"')
    return '        <TextView\n            ' + '\n            '.join(a) + ' />'

def img(id_, src, width='match_parent', height='match_parent', scale='fitXY',
        desc='@null', bg=None, pad=None, margin_top=None, margin_start=None, weight=None):
    a=[]
    if id_: a.append(f'android:id="@+id/{id_}"')
    a += [f'android:layout_width="{width}"', f'android:layout_height="{height}"']
    if weight: a.append(f'android:layout_weight="{weight}"')
    if margin_top is not None: a.append(f'android:layout_marginTop="{margin_top}dp"')
    if margin_start is not None: a.append(f'android:layout_marginStart="{margin_start}dp"')
    if bg: a.append(f'android:background="{bg}"')
    a.append(f'android:contentDescription="{desc}"')
    if pad: a.append(f'android:padding="{pad}dp"')
    a += [f'android:scaleType="{scale}"', f'android:src="{src}"']
    return '        <ImageView\n            ' + '\n            '.join(a) + ' />'

def progress(margin_top=10):
    return ('        <ProgressBar\n'
      '            android:id="@+id/widget_progress"\n'
      '            style="?android:attr/progressBarStyleHorizontal"\n'
      '            android:layout_width="match_parent"\n'
      '            android:layout_height="6dp"\n'
      f'            android:layout_marginTop="{margin_top}dp"\n'
      '            android:max="100"\n            android:progress="0" />')

def root(bg, pad, body, orientation='vertical', gravity=None):
    g=f'\n    android:gravity="{gravity}"' if gravity else ''
    return f'''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="{bg}"
    android:layoutDirection="rtl"
    android:orientation="{orientation}"
    android:padding="{pad}dp"{g}>
{body}
</LinearLayout>
'''

SIZES=['small','medium','large']
def pick(size, vals): return vals[SIZES.index(size)]

def prayer(size):
    pad=pick(size,[12,16,20]); hero=pick(size,[42,58,74]); pill=pick(size,[12,13,14])
    cols=''
    for i in range(1,7):
        cols+=f'''
            <LinearLayout
                android:layout_width="0dp"
                android:layout_height="wrap_content"
                android:layout_weight="1"
                android:gravity="center_horizontal"
                android:orientation="vertical">
{tv(f'widget_prayer_name_{i}', pick(size,[10,11,12]), '#B0BEC5', 'center')}
{tv(f'widget_prayer_time_{i}', pick(size,[11,12,14]), '#FFFFFF', 'center', margin_top=2)}
            </LinearLayout>'''
    body=f'''
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:gravity="center_vertical"
        android:layoutDirection="rtl"
        android:orientation="horizontal">
{tv('widget_title', pill, '#FFFFFF', 'center', 'wrap_content', bg='@drawable/widget_pill_red', pad=(14,4,14,4))}
{tv('widget_footer', pick(size,[11,12,13]), '#90A4AE', 'end', '0dp', weight=1, margin_start=8)}
    </LinearLayout>
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="4dp"
        android:gravity="center_vertical"
        android:layoutDirection="rtl"
        android:orientation="horizontal">
{tv('widget_primary', hero, '#FFFFFF', 'start', '0dp', weight=1)}
{tv('widget_weekday', pick(size,[26,34,44]), '#E3C578', 'end', 'wrap_content', font=RUQAA, line_spacing='1.3')}
    </LinearLayout>
{tv('widget_secondary', pick(size,[14,16,18]), '#FF8A80', 'start')}
{progress(8)}
{tv('widget_tertiary', pick(size,[11,12,13]), '#B0BEC5', 'start', margin_top=6)}
    <ImageView
        android:contentDescription="@null"
        android:layout_width="match_parent"
        android:layout_height="1dp"
        android:layout_marginTop="8dp"
        android:background="@drawable/widget_divider_dark" />
    <LinearLayout
        android:id="@+id/widget_prayer_row"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="8dp"
        android:layoutDirection="rtl"
        android:orientation="horizontal">{cols}
    </LinearLayout>'''
    return root('@drawable/widget_bg_black', pad, body)

def prayer_card(size):
    body=f'''
    <FrameLayout
        android:layout_width="match_parent"
        android:layout_height="0dp"
        android:layout_weight="1"
        android:minHeight="56dp">
{img('widget_hero_photo','@drawable/widget_photo_mosque',desc='@string/widget_prayer_card_name')}
        <LinearLayout
            android:layout_width="match_parent"
            android:layout_height="match_parent"
            android:background="@drawable/widget_scrim_photo"
            android:gravity="center"
            android:orientation="vertical"
            android:padding="10dp">
{tv('widget_primary', pick(size,[40,52,66]), '#FFFFFF', 'center')}
{tv('widget_tertiary', pick(size,[12,13,15]), '#FFFFFF', 'center', margin_top=2)}
        </LinearLayout>
    </FrameLayout>
{tv('widget_title', pick(size,[13,14,15]), '#78909C', 'center', margin_top=10, text='الصلاة القادمة')}
{tv('widget_secondary', pick(size,[18,22,27]), '#1565C0', 'center', lines=2, margin_top=2)}
{tv('widget_footer', pick(size,[11,12,13]), '#90A4AE', 'center', margin_top=4)}'''
    return root('@drawable/widget_bg_white', pick(size,[8,10,12]), body)

def prayer_glass(size):
    body=f'''
{img('widget_hero_photo','@drawable/widget_glass_disc',scale='fitCenter',desc='@string/widget_prayer_glass_name')}
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="match_parent"
        android:gravity="center"
        android:orientation="vertical"
        android:paddingLeft="56dp"
        android:paddingRight="56dp">
{tv('widget_primary', pick(size,[30,40,52]), '#8A6D1F', 'center')}
{tv('widget_weekday', pick(size,[30,40,52]), '#7A5A1E', 'center', font=RUQAA, line_spacing='1.25')}
{tv('widget_tertiary', pick(size,[11,12,14]), '#37474F', 'center', margin_top=2)}
{tv('widget_secondary', pick(size,[14,16,19]), '#263238', 'center', margin_top=4)}
{tv('widget_dense_1', pick(size,[12,13,15]), '#B71C1C', 'center')}
{tv('widget_footer', pick(size,[11,12,13]), '#546E7A', 'center', margin_top=2)}
    </LinearLayout>'''
    return f'''<?xml version="1.0" encoding="utf-8"?>
<FrameLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="@drawable/widget_bg_clear"
    android:layoutDirection="rtl">
{body}
</FrameLayout>
'''

def date(size):
    body=f'''
{tv('widget_title', pick(size,[14,16,18]), '#FFFFFF', 'center', 'wrap_content', bg='@drawable/widget_pill_red', pad=(22,5,22,5))}
{tv('widget_primary', pick(size,[56,76,96]), '#FFFFFF', 'center', margin_top=6)}
{tv('widget_secondary', pick(size,[17,20,24]), '#ECEFF1', 'center')}
{tv('widget_tertiary', pick(size,[13,15,17]), '#E3C578', 'center', margin_top=4)}
{tv('widget_footer', pick(size,[11,12,13]), '#90A4AE', 'center', margin_top=8)}'''
    return root('@drawable/widget_bg_black', pick(size,[12,16,20]), body, gravity='center')

def dhikr(size):
    body=f'''
    <FrameLayout
        android:layout_width="match_parent"
        android:layout_height="0dp"
        android:layout_weight="1"
        android:minHeight="64dp">
{img('widget_hero_photo','@drawable/widget_dhikr_ring_0',scale='fitCenter',desc='@string/widget_dhikr_name')}
        <LinearLayout
            android:layout_width="match_parent"
            android:layout_height="match_parent"
            android:gravity="center"
            android:orientation="vertical"
            android:padding="28dp">
{tv('widget_title', pick(size,[15,18,22]), '#E8A15C', 'center', lines=2)}
{tv('widget_primary', pick(size,[38,50,64]), '#FFFFFF', 'center')}
{tv('widget_secondary', pick(size,[12,13,15]), '#B0BEC5', 'center')}
        </LinearLayout>
    </FrameLayout>
{tv('widget_tertiary', pick(size,[12,13,14]), '#90A4AE', 'center', margin_top=6)}
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:gravity="center_horizontal"
        android:orientation="vertical">
{tv('widget_action', pick(size,[14,15,16]), '#FFFFFF', 'center', 'wrap_content', bg='@drawable/widget_pill_red', pad=(30,6,30,6), margin_top=8, min_height=44)}
    </LinearLayout>'''
    return root('@drawable/widget_bg_black', pick(size,[10,12,14]), body)

ICONS={'wird':'widget_ic_mushaf','ayah':'widget_ic_star_gold','qibla':'widget_ic_kaaba',
       'ramadan':'widget_ic_ramadan'}
TITLES={'wird':'ورد وحضور','ayah':'آية اليوم','qibla':'قبلة وموعد','ramadan':'رمضان'}
def clean(widget):
    def make(size):
        primary=pick(size,[24,30,38]) if widget!='ayah' else pick(size,[19,22,27])
        extra=''
        if widget=='wird':
            days=''.join(tv(f'widget_wird_day_{i}',13,'#F5ECD7','center','0dp',weight=1)
                         for i in range(1,8))
            extra=f'''
{tv('widget_wird_streak', pick(size,[12,13,14]), '#E3C578', 'start', margin_top=8)}
    <LinearLayout
        android:id="@+id/widget_wird_week"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="6dp"
        android:layoutDirection="rtl"
        android:orientation="horizontal">
{days}
    </LinearLayout>'''
        body=f'''
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:gravity="center_vertical"
        android:layoutDirection="rtl"
        android:orientation="horizontal">
{img(None,f'@drawable/{ICONS[widget]}','34dp','34dp',scale='fitCenter')}
{tv('widget_title', pick(size,[14,15,16]), '#17573A', 'start', '0dp', weight=1, margin_start=8, text=TITLES[widget])}
{tv('widget_app_name', 15, '#7A5A1E', 'end', 'wrap_content', font=RUQAA, text='@string/widget_app_name', line_spacing='1.4')}
    </LinearLayout>
{tv('widget_primary', primary, '#0E3D28', 'start', lines=3 if widget=='ayah' else 2, margin_top=12)}
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="8dp"
        android:orientation="vertical">
{tv('widget_secondary', pick(size,[13,14,16]), '#FFFFFF', 'center', 'wrap_content', lines=2, bg='@drawable/widget_pill_red', pad=(16,5,16,5))}
    </LinearLayout>
{tv('widget_tertiary', pick(size,[13,14,15]), '#2B2118', 'start', lines=2, margin_top=10)}
{tv('widget_footer', pick(size,[11,12,13]), '#7A5A1E', 'start', margin_top=6)}{extra}
{progress() if widget!='ayah' else ''}
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="10dp"
        android:orientation="vertical">
{tv('widget_action', pick(size,[13,14,15]), '#FFFFFF', 'center', 'wrap_content', bg='@drawable/widget_button', pad=(20,7,20,7), min_height=44, visibility='gone')}
    </LinearLayout>'''
        return root('@drawable/widget_background', pick(size,[12,16,20]), body)
    return make

def recitation(size):
    body=f'''
{tv('widget_app_name', 15, '#7A5A1E', 'end', font=RUQAA, text='@string/widget_app_name', line_spacing='1.4')}
    <LinearLayout
        android:id="@+id/widget_header_row"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="4dp"
        android:gravity="center_vertical"
        android:layoutDirection="rtl"
        android:orientation="horizontal">
{img('widget_reciter_photo','@drawable/widget_ic_reciter','42dp','42dp',scale='centerCrop',desc='صورة الشيخ',bg='@drawable/widget_button',pad=3)}
{tv('widget_primary', 15, '#0E3D28', 'start', '0dp', weight=1, lines=2, margin_start=8)}
{img('widget_previous','@drawable/widget_ic_audio_previous','42dp','42dp',scale='fitCenter',desc='السابق',bg='@drawable/widget_button',pad=11,margin_start=6)}
{img('widget_play_pause','@drawable/widget_ic_audio_play','48dp','48dp',scale='fitCenter',desc='تشغيل',bg='@drawable/widget_button',pad=13,margin_start=6)}
{img('widget_next','@drawable/widget_ic_audio_next','42dp','42dp',scale='fitCenter',desc='التالي',bg='@drawable/widget_button',pad=11,margin_start=6)}
    </LinearLayout>
{tv('widget_secondary', 13, '#2B2118', 'start', margin_top=6)}
    <FrameLayout
        android:layout_width="match_parent"
        android:layout_height="0dp"
        android:layout_marginTop="8dp"
        android:layout_weight="1">
{img('widget_hero_photo','@drawable/widget_photo_kiswah',desc='@string/widget_recitation_name')}
        <TextView
            android:id="@+id/widget_follow_text"
            android:fontFamily="@font/amiri_bold"
            android:layout_width="match_parent"
            android:layout_height="match_parent"
            android:background="@drawable/widget_scrim_photo"
            android:gravity="center"
            android:includeFontPadding="true"
            android:lineSpacingMultiplier="1.45"
            android:paddingLeft="18dp"
            android:paddingTop="8dp"
            android:paddingRight="18dp"
            android:paddingBottom="8dp"
            android:textColor="#FFFDF4"
            android:textSize="21sp"
            android:textStyle="bold"
            android:visibility="gone" />
    </FrameLayout>
{progress(8)}'''
    return root('@drawable/widget_background', pick(size,[10,12,14]), body)

WIDGETS={'prayer':prayer,'prayer_card':prayer_card,'prayer_glass':prayer_glass,
 'date':date,'dhikr':dhikr,'wird':clean('wird'),'ayah':clean('ayah'),
 'qibla':clean('qibla'),'ramadan':clean('ramadan'),'recitation':recitation}

def variant(xml, font):
    def repl(m):
        tag=m.group(0)
        idm=re.search(r'android:id="@\+id/([^"]+)"',tag)
        if idm and idm.group(1) in FAMILY_IDS:
            return re.sub(r'android:fontFamily="[^"]+"',f'android:fontFamily="{font}"',tag)
        return tag
    return re.sub(r'<TextView\b.*?(?:/>|>)',repl,xml,flags=re.S)

if __name__=='__main__':
    os.makedirs(LAYOUT,exist_ok=True)
    for name,make in WIDGETS.items():
        for size in SIZES:
            xml=make(size)
            with open(os.path.join(LAYOUT,f'widget_{name}_{size}.xml'),'w') as f: f.write(xml)
            for fam,font in [('amiri',AMIRI),('ruqaa',RUQAA),('cairo',CAIRO),('tajawal',TAJAWAL)]:
                with open(os.path.join(LAYOUT,f'widget_{name}_{size}_{fam}.xml'),'w') as f:
                    f.write(variant(xml,font))
    print('generated',len(WIDGETS)*len(SIZES)*3,'layouts')
