"""Static, bounded permission inspection; not a penetration test."""
import json,re
from pathlib import Path
PERMS={'activeTab','scripting','storage','downloads'}
ORIGINS={'https://images.openai.com/*','https://chatgpt.com/*','https://chat.openai.com/*'}
def review(root):
    e=root/'extensao';m=json.loads((e/'manifest.json').read_text(encoding='utf-8'));issues=[]
    p=set(m.get('permissions',[]));o=set(m.get('optional_host_permissions',[]))
    if m.get('manifest_version')!=3:issues.append('manifest_version')
    if p!=PERMS or o!=ORIGINS or m.get('host_permissions') or m.get('optional_permissions'):issues.append('unexpected_permissions')
    if any(k in m for k in ('externally_connectable','web_accessible_resources','content_scripts','oauth2','content_security_policy')):issues.append('manifest_review_required')
    for f in e.glob('*.js'):
        s=f.read_text(encoding='utf-8')
        if re.search(r'chrome\.(cookies|history|debugger)\b|\beval\s*\(|new\s+Function\s*\(',s):issues.append('sensitive_api_or_dynamic_code')
    return {'manifest_v3':m.get('manifest_version')==3,'permissions':sorted(p),'optional_origins':sorted(o),'issues':sorted(set(issues)),'static_only':True}
if __name__=='__main__':print(json.dumps(review(Path(__file__).resolve().parent),indent=2))
