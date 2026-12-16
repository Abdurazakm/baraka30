"""Create a standalone review copy from the same texts the Flutter reader uses."""
from pathlib import Path
import json
import hashlib
import re

root = Path(__file__).resolve().parents[1]

def read(path):
    return (root / path).read_text(encoding='utf8')

def dart_rows(name):
    body = read('lib/services/'+name+'.dart').split('<List<String>>', 1)[1].strip().rstrip(';')
    return json.loads(re.sub(r',\s*\]', ']', body))

def numbered(source):
    for part in source.split(' • '):
        match = re.fullmatch(r'(Bukhari|Muslim) (\d.*)', part)
        if not match:
            continue
        for span in match[2].split(', '):
            if '–' in span:
                a, b = map(int, span.split('–'))
                for n in range(a,b+1):
                    yield match[1].lower()+':'+str(n)
            else:
                yield match[1].lower()+':'+span

def packet():
    reports = dict(re.findall(r"'([^']+:\d+[a-z]?)': (\d+)", read('lib/services/report_links.dart')))
    rows = []
    chapters = read('assets/data/seerah.txt').strip().split('\n\n')
    for i,(chapter,study,quiz) in enumerate(zip(chapters,dart_rows('study_lessons'),dart_rows('review_questions'),strict=True)):
        header,*paras=chapter.splitlines()
        period,title,sources=header.split('|')
        assert len(study)==14 and len(quiz)==6
        item=dict(number=i+1,period=period,title=title,sources=sources,body=paras,
                  references={k:reports[k] for k in numbered(sources)},study=study,quiz=quiz)
        item['digest']=hashlib.sha256(json.dumps(item,sort_keys=True).encode()).hexdigest()
        rows.append(item)
    assert len(rows)==36
    return rows

if __name__=='__main__':
    content=json.dumps(packet(),ensure_ascii=False).replace('<', r'\u003c')
    html=read('tool/study_review.html').replace('/*CHAPTERS*/',content)
    (root/'audit/SEERAH_REVIEW.html').write_text(html,encoding='utf8')
    print('Generated 36 review records, 72 companion readings and 108 language-specific quizzes.')
