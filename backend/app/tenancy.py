"""Per-university configuration (branding, grading, attendance and messaging policies)."""
from __future__ import annotations

import copy
import re

from .permissions import DEFAULT_PERMISSIONS

DEFAULT_SETTINGS: dict = {
    "branding": {
        "display_name": None,
        "logo_url": None,
        "primary_color": "#c9a646",
        "accent_color": "#c9a646",
    },
    "languages": ["ar", "en"],
    "default_language": "ar",
    "security": {
        # Administrative accounts must enrol a second factor (TOTP).
        "require_mfa_for_admins": True,
        # a code by SMS at the first sign-in of an account created with a temporary password
        "first_login_otp": True,
        # also required for these roles, and for whoever holds one of these capabilities
        "mfa_required_roles": [],
        "mfa_required_capabilities": [],
        # second-factor methods users may choose: authenticator app and/or SMS code
        "mfa_methods": ["totp", "sms"],
        # wrong passwords in a row before the account is locked, and for how long
        "max_login_failures": 5,
        "lockout_minutes": 15,
    },
    "grading": {
        "pass_mark": 50,
        # (minimum percentage, letter, Arabic label)
        "scale": [
            [85, "A", "ممتاز"],
            [75, "B", "جيد جداً"],
            [65, "C", "جيد"],
            [50, "D", "مقبول"],
            [0, "F", "راسب"],
        ],
        "low_performance_percent": 50,
    },
    "materials": {
        # students may share files (summaries…) in the courses they study; reviewed before they appear
        "student_uploads": True,
        "max_pending_per_student": 5,
    },
    "documents": {
        # students may issue their own enrolment certificate (marked as issued at the student's request)
        "student_self_enrollment": False,
        # how long a printed document stays valid when checked (days, 0 = no limit)
        "valid_days": 90,
    },
    "attendance": {
        # lectures: a student is late this many minutes after the session starts
        "late_after_minutes": 15,
        "default_duration_minutes": 90,
        # staff shifts: an employee is late this many minutes after the shift starts, and
        # leaving more than staff_early_leave_minutes before its end is flagged (0 = not checked)
        "staff_late_after_minutes": 15,
        "staff_early_leave_minutes": 15,
        "staff_default_duration_minutes": 480,
        # the work day of the fixed entrance QR (local time, Africa/Tripoli)
        "staff_work_start": "08:00",
        # check-in opens this many minutes before a session starts
        "open_before_minutes": 10,
        # after a valid scan, the student has this long to finish (location, live photo, upload)
        "scan_ticket_seconds": 120,
        "rotation_seconds": 15,
        "warning_absence_percent": 15,
        "limit_absence_percent": 25,
        "default_radius_m": 150,
        # risk score at or above which a check-in waits for human review
        "review_threshold": 50,
        "selfie_retention_days": 30,
        # points each signal adds to a check-in's risk score
        "risk_weights": {"outside_geofence": 50, "no_device_id": 20, "shared_device": 60,
                         "device_used_by_other_account": 30, "new_device": 15, "face_mismatch": 60},
        # Per risk level: which extra factors are required.
        "levels": {
            "normal": {"require_location": False, "require_selfie": False},
            "high": {"require_location": True, "require_selfie": True},
        },
    },
    # AI features (Claude). Off for everyone while the server has no ANTHROPIC_API_KEY.
    "ai": {
        "enabled": True,
        "students": True,     # study advisor, outcome prediction, draft review
        "staff": True,        # course summaries, feedback drafts, questions, reports, wording
        "assistant": True,    # questions about the platform and the regulations, for everyone
    },
    # who decides the requests to delete an account for good: the faculty administration of the
    # account's faculty ("faculty") or the university administration only ("university")
    "accounts": {"deletion_approver": "faculty"},
    # registration rules, checked whenever students are registered in a course
    "registration": {
        "enforce_prerequisites": True,   # a course's prerequisites must have been passed
        "block_passed_repeat": True,     # a course already passed cannot be taken again
        "block_schedule_clash": True,    # no two courses of the same term at the same time
        "max_credits_per_term": 21,      # 0 = no limit
        "min_credits_per_term": 12,      # shown as a warning on the student's load, never blocks
    },
    "messaging": {
        # whom students may start conversations with: course_staff (the teaching staff of
        # their courses), faculty (also their faculty's staff and administration) or none
        "student_can_message": "course_staff",
        "max_attachment_mb": 5,
    },
    "notifications": {
        "sms_enabled": False,
        # categories whose urgent messages also go out by SMS when SMS is enabled
        "sms_categories": ["official_warning", "admin_notice"],
        # Resala template ids per kind of message (sms_templates.CATALOG): {key: {id, id_university}}
        "sms_templates": {},
        # price of one SMS part, for the cost shown before sending and kept for each notification
        "sms_price": 0.1,
        "sms_currency": "د.ل",
        "due_reminder_hours": 24,
        # per role, the notification topics (notifications.TOPICS) its members may switch off for
        # themselves; official warnings and urgent notifications always arrive
        "mutable_topics": {"teacher": ["submission_received"], "assistant": ["submission_received"]},
        # tone each kind of notification plays on phones (names in notifications.TONES)
        "tones": {"normal": "chime", "important": "rising", "urgent": "alarm", "official_warning": "siren"},
    },
    # the app's launch screen and start-up sound; set by the platform administrator only
    # the mobile app's versions (build numbers): below min_build it must update before going on;
    # below latest_build it is told an update exists. 0 turns each check off.
    "app": {
        "min_build": 0,
        "latest_build": 0,
        "android_url": "https://play.google.com/store/apps/details?id=ly.edu.nalut.nalut_university",
        "ios_url": "",
        "message": "",
        # shown on the public privacy and account-deletion pages (Google Play asks for one)
        "contact_email": "",
        "developer_name": "",
    },
    "launch": {
        "enabled": True,
        "duration_ms": 1800,  # minimum time on screen, 0-6000
        "title": "منصة الجامعة الذكية",
        "subtitle": "",  # empty: the university's name
        "background": "#2B2622",
        "foreground": "#F7F4EC",
        "accent": "#C9A646",
        "show_loader": True,
        "sound": "welcome",  # a name from notifications.LAUNCH_SOUNDS or TONES, or "none"
    },
    "archive": {
        # staff offices (besides faculty / university administration) allowed to manage student files
        "offices": ["registrar"],
        "max_file_mb": 10,
    },
    # which roles hold each configurable capability (see permissions.py); platform admin only
    "permissions": DEFAULT_PERMISSIONS,
    "uploads": {
        "allowed_extensions": ["pdf", "docx", "doc", "pptx", "xlsx", "txt", "png", "jpg", "jpeg", "zip"],
        "max_file_mb": 20,
    },
}


def _merge(base: dict, override: dict) -> dict:
    out = copy.deepcopy(base)
    for key, value in (override or {}).items():
        if isinstance(value, dict) and isinstance(out.get(key), dict):
            out[key] = _merge(out[key], value)
        else:
            out[key] = copy.deepcopy(value)
    return out


def effective_settings(university, faculty=None) -> dict:
    merged = _merge(DEFAULT_SETTINGS, university.settings if university else {})
    if faculty is not None and faculty.settings:
        merged = _merge(merged, faculty.settings)
    return merged


def letter_for(percent: float, grading: dict) -> tuple[str, str]:
    for minimum, letter, label in grading["scale"]:
        if percent >= minimum:
            return letter, label
    return "F", ""


_HEX_COLOR = re.compile(r"^#[0-9A-Fa-f]{6}$")


def validate_launch(launch: dict) -> dict:
    """Checks and normalises the launch screen settings (HTTP 400 on bad values)."""
    from fastapi import HTTPException

    from .notifications import LAUNCH_SOUNDS, TONES

    if not isinstance(launch, dict) or set(launch) - set(DEFAULT_SETTINGS["launch"]):
        raise HTTPException(status_code=400, detail="إعدادات شاشة البداية غير صحيحة")
    out = dict(launch)
    try:
        out["duration_ms"] = int(out["duration_ms"])
    except (TypeError, ValueError):
        raise HTTPException(status_code=400, detail="مدة شاشة البداية غير صحيحة") from None
    if not 0 <= out["duration_ms"] <= 6000:
        raise HTTPException(status_code=400, detail="مدة شاشة البداية بين 0 و 6 ثوانٍ")
    for key in ("background", "foreground", "accent"):
        if not isinstance(out[key], str) or not _HEX_COLOR.match(out[key]):
            raise HTTPException(status_code=400, detail="لون غير صحيح")
    for key, limit in (("title", 60), ("subtitle", 80)):
        out[key] = str(out[key] or "").strip()[:limit]
    out["enabled"] = bool(out["enabled"])
    out["show_loader"] = bool(out["show_loader"])
    if out["sound"] != "none" and out["sound"] not in LAUNCH_SOUNDS and out["sound"] not in TONES:
        raise HTTPException(status_code=400, detail="نغمة تشغيل غير معروفة")
    return out


# (section, key) -> (minimum, maximum) for the numbers an administration may change
NUMBER_LIMITS = {
    ("security", "max_login_failures"): (3, 20), ("security", "lockout_minutes"): (1, 1440),
    ("attendance", "late_after_minutes"): (0, 180), ("attendance", "default_duration_minutes"): (5, 720),
    ("attendance", "staff_late_after_minutes"): (0, 240), ("attendance", "staff_early_leave_minutes"): (0, 240),
    ("attendance", "staff_default_duration_minutes"): (30, 960), ("attendance", "open_before_minutes"): (0, 120),
    ("attendance", "scan_ticket_seconds"): (30, 600),
    ("attendance", "rotation_seconds"): (5, 120), ("attendance", "warning_absence_percent"): (0, 100),
    ("attendance", "limit_absence_percent"): (0, 100), ("attendance", "review_threshold"): (1, 300),
    ("attendance", "default_radius_m"): (20, 5000), ("attendance", "selfie_retention_days"): (1, 365),
    ("grading", "pass_mark"): (0, 100), ("grading", "low_performance_percent"): (0, 100),
    ("notifications", "due_reminder_hours"): (1, 168), ("messaging", "max_attachment_mb"): (1, 25),
    ("notifications", "sms_price"): (0, 100),
    ("documents", "valid_days"): (0, 3650),
    ("app", "min_build"): (0, 2_000_000_000), ("app", "latest_build"): (0, 2_000_000_000),
    ("materials", "max_pending_per_student"): (1, 50),
    ("registration", "max_credits_per_term"): (0, 60), ("registration", "min_credits_per_term"): (0, 60),
}
NUMBER_LABELS = {
    "max_login_failures": "عدد محاولات الدخول الخاطئة", "lockout_minutes": "مدة قفل الحساب",
    "late_after_minutes": "التأخر عن المحاضرة", "default_duration_minutes": "مدة المحاضرة الافتراضية",
    "staff_late_after_minutes": "التأخر عن الدوام", "staff_early_leave_minutes": "الانصراف المبكر",
    "staff_default_duration_minutes": "مدة الدوام الافتراضية", "open_before_minutes": "فتح التسجيل قبل البداية",
    "scan_ticket_seconds": "مهلة إكمال التسجيل بعد المسح",
    "rotation_seconds": "مدة صلاحية الرمز", "warning_absence_percent": "نسبة غياب التنبيه",
    "limit_absence_percent": "حد الغياب", "review_threshold": "درجة المراجعة", "default_radius_m": "نطاق القاعة",
    "selfie_retention_days": "مدة الاحتفاظ بالصور", "pass_mark": "درجة النجاح",
    "low_performance_percent": "حد الأداء الضعيف", "due_reminder_hours": "التذكير قبل التسليم",
    "max_attachment_mb": "حجم المرفق", "sms_price": "سعر الرسالة النصية", "valid_days": "مدة صلاحية الوثيقة", "min_build": "أقل إصدار مسموح", "latest_build": "أحدث إصدار", "max_pending_per_student": "ملفات الطالب قيد المراجعة",
    "max_credits_per_term": "الحد الأعلى للوحدات في الفصل", "min_credits_per_term": "الحد الأدنى للوحدات في الفصل",
}
RISK_SIGNALS = ("outside_geofence", "no_device_id", "shared_device", "device_used_by_other_account",
                "new_device", "face_mismatch")
STUDENT_MESSAGING = ("course_staff", "faculty", "none")
NOTIFICATION_CATEGORIES = ("announcement", "academic_note", "official_warning", "admin_notice", "system")


def validate_policies(changes: dict) -> None:
    """Range and shape checks for the policy sections; HTTP 400 naming the field in Arabic."""
    from fastapi import HTTPException

    def bad(msg: str):
        raise HTTPException(status_code=400, detail=msg)

    for (section, key), (lo, hi) in NUMBER_LIMITS.items():
        part = changes.get(section)
        if not isinstance(part, dict) or key not in part:
            continue
        try:
            value = float(part[key])
        except (TypeError, ValueError):
            bad(f"{NUMBER_LABELS[key]}: أدخل رقماً")
        if not lo <= value <= hi:
            bad(f"{NUMBER_LABELS[key]} يجب أن يكون بين {lo} و {hi}")
    reg = changes.get("registration") or {}
    if reg.get("max_credits_per_term") and float(reg.get("min_credits_per_term") or 0) > float(reg["max_credits_per_term"]):
        bad("الحد الأدنى للوحدات أكبر من الحد الأعلى")
    att = changes.get("attendance") or {}
    if "warning_absence_percent" in att and "limit_absence_percent" in att \
            and float(att["warning_absence_percent"]) > float(att["limit_absence_percent"]):
        bad("نسبة غياب التنبيه يجب ألا تتجاوز حد الغياب")
    weights = att.get("risk_weights")
    if weights is not None:
        if not isinstance(weights, dict) or not set(weights) <= set(RISK_SIGNALS):
            bad("مؤشرات المخاطر غير صحيحة")
        for k, v in weights.items():
            if not isinstance(v, (int, float)) or not 0 <= v <= 100:
                bad("وزن كل مؤشر مخاطر بين 0 و 100")
    levels = att.get("levels")
    if levels is not None:
        if not isinstance(levels, dict) or not set(levels) <= {"normal", "high"} or any(
                not isinstance(v, dict) or not set(v) <= {"require_location", "require_selfie"}
                or not all(isinstance(x, bool) for x in v.values()) for v in levels.values()):
            bad("مستويات التحقق في الحضور غير صحيحة")
    msg = changes.get("messaging") or {}
    if "student_can_message" in msg and msg["student_can_message"] not in STUDENT_MESSAGING:
        bad("سياسة مراسلة الطلبة غير معروفة")
    tpl = (changes.get("notifications") or {}).get("sms_templates")
    if tpl is not None:
        from .sms_templates import validate_ids

        try:
            changes["notifications"]["sms_templates"] = validate_ids(tpl)
        except ValueError as exc:
            bad(str(exc))
    mutable = (changes.get("notifications") or {}).get("mutable_topics")
    if mutable is not None:
        from .models import Role
        from .notifications import TOPICS

        if not isinstance(mutable, dict) or not set(mutable) <= set(Role.ALL) - {Role.PLATFORM_ADMIN} or any(
                not isinstance(v, list) or not set(v) <= set(TOPICS) for v in mutable.values()):
            bad("أنواع الإشعارات القابلة للإيقاف غير صحيحة")
    app_cfg = changes.get("app") or {}
    for k in ("android_url", "ios_url"):
        v = app_cfg.get(k)
        if v not in (None, "") and (not isinstance(v, str) or not v.startswith("https://") or len(v) > 300):
            bad("رابط المتجر يبدأ بـ https:// (حتى 300 حرف)")
    em = app_cfg.get("contact_email")
    if em not in (None, "") and (not isinstance(em, str) or "@" not in em or len(em) > 120 or " " in em.strip()):
        bad("بريد التواصل غير صحيح")
    dn = app_cfg.get("developer_name")
    if dn is not None and (not isinstance(dn, str) or len(dn) > 120):
        bad("اسم الجهة المطوّرة حتى 120 حرفاً")
    if app_cfg.get("message") is not None and (not isinstance(app_cfg["message"], str) or len(app_cfg["message"]) > 300):
        bad("رسالة التحديث حتى 300 حرف")
    ws = (changes.get("attendance") or {}).get("staff_work_start")
    if ws is not None:
        import re

        if not isinstance(ws, str) or not re.fullmatch(r"([01]\d|2[0-3]):[0-5]\d", ws):
            bad("بداية الدوام بصيغة ساعة:دقيقة مثل 08:00")
    cur = (changes.get("notifications") or {}).get("sms_currency")
    if cur is not None and (not isinstance(cur, str) or not 1 <= len(cur.strip()) <= 10):
        bad("عملة الرسائل النصية من 1 إلى 10 أحرف")
    cats = (changes.get("notifications") or {}).get("sms_categories")
    if cats is not None and (not isinstance(cats, list) or not set(cats) <= set(NOTIFICATION_CATEGORIES)):
        bad("نوع إشعار غير معروف في الرسائل النصية")
    scale = (changes.get("grading") or {}).get("scale")
    if scale is not None:
        ok = isinstance(scale, list) and 2 <= len(scale) <= 12 and all(
            isinstance(r, list) and len(r) == 3 and isinstance(r[0], (int, float)) and 0 <= r[0] <= 100
            and isinstance(r[1], str) and 1 <= len(r[1].strip()) <= 4 and isinstance(r[2], str)
            and 1 <= len(r[2].strip()) <= 40 for r in scale)
        if not ok:
            bad("سلم التقديرات غير صحيح: لكل تقدير حد أدنى بين 0 و 100 ورمز واسم")
        mins = [r[0] for r in scale]
        if mins != sorted(mins, reverse=True) or len(set(mins)) != len(mins) or mins[-1] != 0:
            bad("رتّب سلم التقديرات من الأعلى للأدنى بحدود مختلفة، وآخرها يبدأ من 0")
