"""Public pages an app store asks for: the privacy policy (/privacy) and how to have an account and
its data deleted (/delete-account). They describe what the platform actually does; keep them in
step with it (and with the store's data safety form)."""
from __future__ import annotations

from html import escape

from fastapi import APIRouter, Depends
from fastapi.responses import HTMLResponse
from sqlalchemy.orm import Session

from ..db import get_db
from ..deps import main_university
from ..tenancy import effective_settings

router = APIRouter(include_in_schema=False)

CSS = """body{font-family:system-ui,'Noto Sans Arabic',sans-serif;max-width:860px;margin:0 auto;padding:24px 18px;line-height:1.9;
color:#222;background:#faf8f4}h1{font-size:28px}h2{font-size:20px;margin-top:28px;border-bottom:2px solid #c9a646;padding-bottom:4px}
.en{direction:ltr;text-align:left;border-top:1px solid #ccc;margin-top:40px;padding-top:12px;color:#333}
.muted{color:#666;font-size:14px}table{border-collapse:collapse;width:100%}td,th{border:1px solid #ddd;padding:6px 8px;text-align:start}"""


def _ctx(db: Session) -> tuple[str, str, str]:
    uni = main_university(db)
    cfg = effective_settings(uni) if uni else {"app": {}, "branding": {}}
    name = (cfg["branding"].get("display_name") if uni else None) or (uni.name if uni else "جامعة نالوت")
    app = cfg.get("app") or {}
    return name, (app.get("contact_email") or "").strip(), (app.get("developer_name") or "").strip()


def _page(title: str, body: str) -> HTMLResponse:
    return HTMLResponse(f"""<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>{title}</title><style>{CSS}</style></head>
<body>{body}</body></html>""", headers={"Cache-Control": "no-cache",
        "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'; img-src 'self'"})


@router.get("/privacy")
def privacy(db: Session = Depends(get_db)):
    name, email, dev = _ctx(db)
    e = escape
    contact = f'<a href="mailto:{e(email)}">{e(email)}</a>' if email else "صندوق الشكاوى والمقترحات في المنصة، أو إدارة الكلية"
    contact_en = f'<a href="mailto:{e(email)}">{e(email)}</a>' if email else "the complaints box in the platform, or the faculty administration"
    by = f" التي طوّرها {e(dev)}" if dev else ""
    return _page("سياسة الخصوصية", f"""
<h1>سياسة الخصوصية — منصة {e(name)} الذكية</h1>
<p>توضح هذه السياسة ما تجمعه منصة {e(name)} الذكية{by} (الموقع والتطبيق) من بيانات، ولماذا، وكيف تُحمى وتُحذف.
المنصة مخصصة لطلبة الجامعة وأعضاء هيئة التدريس والموظفين، وتُنشأ الحسابات من إدارة الجامعة، ولا تُستخدم للإعلانات.</p>
<h2>البيانات التي نعالجها</h2>
<table><tr><th>البيانات</th><th>الغرض</th></tr>
<tr><td>الاسم، البريد الإلكتروني، رقم الهاتف، رقم القيد أو الرقم الوظيفي، الكلية والقسم</td><td>إنشاء الحساب وتسجيل الدخول والتعريف داخل الجامعة، ورموز التحقق عبر الرسائل النصية</td></tr>
<tr><td>البيانات الدراسية: المقررات والدرجات والحضور والمهام والطلبات</td><td>تقديم الخدمة التعليمية والإدارية نفسها</td></tr>
<tr><td>الموقع الجغرافي الدقيق — لحظة تسجيل الحضور فقط، ولا يُتتبع في الخلفية</td><td>التأكد من التواجد في القاعة أو مكان العمل ومنع التسجيل عن بُعد</td></tr>
<tr><td>صورة حية (سيلفي) — فقط في الجلسات التي تطلبها</td><td>التحقق من هوية من يسجل الحضور؛ تُخزن مشفرة وتُحذف تلقائياً بعد مدة محددة</td></tr>
<tr><td>البلوتوث — فقط عند اختيار التسجيل بالبلوتوث</td><td>التقاط إشارة هاتف الأستاذ للتأكد من التواجد في القاعة؛ لا يُحفظ أي جهاز قريب</td></tr>
<tr><td>الملفات والصور التي يرفعها المستخدم، والرسائل والشكاوى</td><td>تسليم المهام والمعاملات والتواصل داخل الجامعة</td></tr>
<tr><td>معرّف عشوائي للجهاز ورمز الإشعارات</td><td>إرسال الإشعارات، وكشف تسجيل حضور أكثر من حساب من جهاز واحد</td></tr>
<tr><td>سجل العمليات (من فعل ماذا ومتى)</td><td>الأمان والتدقيق ومنع التلاعب</td></tr></table>
<h2>المشاركة مع جهات أخرى</h2>
<p>لا نبيع البيانات ولا نشاركها لأغراض تسويقية. نستعين بمزودي خدمات يعالجون الحد الأدنى من البيانات نيابة عنا فقط:
خدمة الرسائل النصية (رقم الهاتف ونص الرسالة)، وخدمة إشعارات Firebase من Google (رمز الإشعارات)، وخدمة الذكاء الاصطناعي
عند تفعيلها من الجامعة (بيانات دراسية دون أسماء أو أرقام قيد، وبعد موافقة الطالب نفسه).</p>
<h2>الحماية</h2>
<p>تنتقل كل البيانات مشفرة (HTTPS)، وتُخزن الصور الحية والبيانات الحساسة مشفرة، ويُقيد الاطلاع على البيانات بالصلاحيات،
ويُسجل كل إجراء مهم في سجل تدقيق محمي.</p>
<h2>الاحتفاظ والحذف</h2>
<p>تُحفظ البيانات طوال ارتباط صاحبها بالجامعة وما تتطلبه اللوائح الجامعية (كالسجل الأكاديمي). يمكن لصاحب الحساب طلب حذف حسابه
وبياناته — انظر <a href="/delete-account">صفحة حذف الحساب</a>.</p>
<h2>الأطفال</h2><p>المنصة موجهة لطلبة الجامعة والعاملين فيها، وليست موجهة للأطفال.</p>
<h2>التواصل</h2><p>للاستفسار عن الخصوصية: {contact}.</p>
<p class="muted">قد تُحدّث هذه السياسة، ويُنشر أي تعديل على هذه الصفحة.</p>
<div class="en"><h2>Privacy policy (summary in English)</h2>
<p>The {e(name)} smart platform (web and app) is for the university's students, teaching staff and employees; accounts are created by the university.
It processes: name, email, phone number, student/staff number, faculty and academic records (courses, grades, attendance, assignments, requests);
precise location only at the moment of an attendance check-in (no background tracking); a live photo only in sessions that require it (stored encrypted,
deleted automatically); Bluetooth only when checking in by Bluetooth; files, messages and complaints users submit; a random device identifier and a
push notification token; and an audit log of actions. Data is not sold or used for advertising. Service providers process the minimum needed on our
behalf: an SMS provider, Google Firebase Cloud Messaging and, when enabled by the university, an AI service receiving de-identified data after the
student's consent. All data is encrypted in transit. Users can request deletion of their account and data at <a href="/delete-account">/delete-account</a>.
Contact: {contact_en}.</p></div>""")


@router.get("/delete-account")
def delete_account_page(db: Session = Depends(get_db)):
    name, email, _ = _ctx(db)
    e = escape
    mail = f' أو راسلنا على <a href="mailto:{e(email)}">{e(email)}</a> من بريدك المسجل في المنصة' if email else ""
    mail_en = f', or email <a href="mailto:{e(email)}">{e(email)}</a> from the address registered in the platform' if email else ""
    return _page("حذف الحساب", f"""
<h1>طلب حذف الحساب والبيانات — منصة {e(name)} الذكية</h1>
<h2>طريقة الطلب</h2><ol>
<li>من التطبيق: <b>المزيد ← حسابي ← طلب حذف الحساب</b>، واكتب السبب ثم أرسل.</li>
<li>من المتصفح: سجّل الدخول ثم <b>حسابي ← طلب حذف الحساب</b>.</li>
<li>أو راجع إدارة كليتك أو شؤون الطلبة{mail}.</li></ol>
<p>يصل الطلب إلى الإدارة المختصة، ويصلك إشعار بقرارها.</p>
<h2>ما يُحذف</h2>
<p>عند الموافقة يُحذف الحساب نهائياً مع ما يخصه: بيانات الملف، الصور الحية، الملفات المرفوعة، الرسائل، رموز الإشعارات،
وسجلات الأجهزة.</p>
<h2>ما قد يُحتفظ به</h2>
<p>يبقى في سجل التدقيق قيد بأن الحساب حُذف (الاسم ورقم القيد) لأغراض الأمان، وتحتفظ الجامعة بالسجل الأكاديمي الرسمي
(النتائج المعتمدة) وفق لوائحها، خارج التطبيق. النسخ الاحتياطية تُستبدل تلقائياً خلال 14 يوماً.</p>
<div class="en"><h2>How to delete your account (English)</h2>
<p>In the app: More → My account → Request account deletion, write the reason and send. On the web: sign in, then My account → Request account deletion.
You can also contact your faculty administration{mail_en}. Once approved, the account is permanently deleted with its profile data, live photos,
uploaded files, messages, notification tokens and device records. The audit log keeps a note that the account was deleted (name and number) for
security, and the university keeps the official academic record under its regulations. Backups roll over within 14 days.</p></div>""")
