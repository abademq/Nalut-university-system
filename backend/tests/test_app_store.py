"""App versions (forced update), the store's public pages, and asking to delete one's own account."""
from app.models import AccountDeletionRequest

STUDENT = "s.ali@nalut.edu.ly"


def test_forced_update_blocks_old_builds_only(client, as_, db, monkeypatch):
    from app.models import University
    from app.routers import launch
    from test_platform import platform

    launch.reset_app_cache()

    h = as_(STUDENT)
    assert client.get("/api/me", headers={**h, "X-App-Build": "1005", "X-App-Platform": "android"}).status_code == 200
    # set by the platform administrator acting in the university
    ph = {**platform(client), "X-Act-As-University": str(db.query(University).filter_by(code="nalut").one().id)}
    r = client.put("/api/settings", headers=ph, json={"settings": {"app": {"min_build": 1010, "latest_build": 1012}}})
    assert r.status_code == 200, r.text
    assert client.put("/api/settings", headers=as_("president@nalut.edu.ly"),
                      json={"settings": {"app": {"min_build": 1}}}).status_code == 403
    v = client.get("/api/app/version?platform=android&build=1005").json()
    assert v["update_required"] and v["store_url"].startswith("https://play.google.com/")
    assert client.get("/api/app/version?platform=android&build=1011").json() == {**client.get(
        "/api/app/version?platform=android&build=1011").json(), "update_required": False, "update_available": True}
    old = client.get("/api/me", headers={**h, "X-App-Build": "1005", "X-App-Platform": "android"})
    assert old.status_code == 426 and old.json()["update_required"]
    assert client.get("/api/me", headers={**h, "X-App-Build": "1010"}).status_code == 200
    assert client.get("/api/me", headers=h).status_code == 200  # the web and local builds are never stopped
    launch.reset_app_cache()


def test_store_pages_are_public():
    from fastapi.testclient import TestClient

    from app.main import app

    c = TestClient(app)
    p = c.get("/privacy")
    assert p.status_code == 200 and "سياسة الخصوصية" in p.text and "Privacy policy" in p.text
    d = c.get("/delete-account")
    assert d.status_code == 200 and "طلب حذف الحساب" in d.text


def test_own_deletion_request(client, as_, db):
    h = as_(STUDENT)
    assert client.get("/api/me/deletion-request", headers=h).json() is None
    r = client.post("/api/me/deletion-request", headers=h, json={"reason": "تخرجت ولا أحتاج الحساب"})
    assert r.status_code == 200, r.text
    assert client.post("/api/me/deletion-request", headers=h, json={"reason": "مرة أخرى"}).status_code == 400
    assert client.get("/api/me/deletion-request", headers=h).json()["status"] == "pending"
    req = db.query(AccountDeletionRequest).one()
    assert req.reason.startswith("بطلب صاحب الحساب")
    assert client.post("/api/me/deletion-request", headers=as_("president@nalut.edu.ly"),
                       json={"reason": "تجربة الحذف"}).status_code == 400


def test_course_roster_with_absence_and_work(client, as_):
    t = as_("t.ahmed@nalut.edu.ly")
    cs101 = next(c["id"] for c in client.get("/api/courses", headers=t).json() if c["code"] == "CS101")
    plain = client.get(f"/api/courses/{cs101}/students", headers=t).json()
    assert plain and "absence_percent" not in plain[0]
    rows = client.get(f"/api/courses/{cs101}/students?details=true", headers=t).json()
    assert len(rows) == len(plain)
    r = rows[0]
    assert {"absence_percent", "absent", "sessions", "submitted", "assignments"} <= set(r)
    assert r["assignments"] >= 1 and r["sessions"] >= 1
    assert client.get(f"/api/courses/{cs101}/students?details=true", headers=as_(STUDENT)).status_code in (403, 404)
