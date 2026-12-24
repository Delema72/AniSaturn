"""Offline regression: never calls the account API, sends codes or creates an account."""
import json,re
from pathlib import Path
root=Path(__file__).resolve().parents[1]
def read(path):return (root/path).read_text(encoding="utf-8")
codes=read("lib_src/libanixart/include/anixart/ApiErrorCodes.hpp")
for enum,member,code in [
    ("SignUpCode","EmailServiceDisallowed",9),("VerifyCode","InvalidHash",9),("VerifyCode","EmailServiceDisallowed",10),
    ("ResendCode","InvalidHash",5),("RestoreVerifyCode","InvalidHash",6)]:
    block=re.search(r"enum class "+enum+r"\s*\{([^}]+)\}",codes).group(1)
    assert re.search(r"\b"+member+r"\s*=\s*"+str(code)+r"\b",block), (enum,member,code)
signup=read("src/Auth/SignUpViewController.mm")
assert 'error_code == SignUpCode::EmailServiceDisallowed' in signup
assert 'case VerifyCode::InvalidHash:' in signup
assert 'case VerifyCode::EmailServiceDisallowed:' in signup
assert 'case ResendCode::InvalidHash:' in signup
restore=read("src/Auth/RestoreViewController.mm")
assert 'case RestoreVerifyCode::InvalidHash:' in restore
for locale in ["ru","en"]:
    content=read("lang/"+locale+".lproj/Localizable.strings")
    for key in ["app.auth.error.email_service_disallowed","app.auth.error.email_service_disallowed_detail","app.auth.error.invalid_hash","app.auth.error.invalid_hash_detail"]:
        assert '"'+key+'"' in content,(locale,key)
fixture=json.loads(read("tests/showcase-ui-fixture.json"))
assert "SYNTHETIC" in fixture["description"]
assert sum(fixture["profile"][k] for k in ["watching_count","plan_count","completed_count","hold_on_count","dropped_count"])==649
assert fixture["privacyVariant"]["is_stats_hidden"] and fixture["privacyVariant"]["is_counts_hidden"]
assert fixture["missingVariant"]["watching_count"] is None
assert fixture["profile"]["release_comments_preview"][1]["is_spoiler"]
assert "token" not in json.dumps(fixture).lower().replace("no tokens","")
print("offline auth mapping and synthetic showcase fixture checks passed")
