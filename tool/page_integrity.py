"""Compare page regions to a separate metadata-derived sequence of identifiers."""
import json
from xml.etree import ElementTree
from check_origins import sha, ROOT, OUT


def digest(rows):
    return sha(json.dumps(rows, separators=(',', ':')).encode('ascii'))


def reference(xml, expected):
    if sha(xml) != expected:
        raise ValueError('Unexpected metadata source')
    tree = ElementTree.fromstring(xml)
    def section(path, count):
        nodes = tree.findall(path)
        if [int(n.attrib['index']) for n in nodes] != list(range(1, count+1)):
            raise ValueError('Incomplete section '+path)
        return nodes
    def pairs(path, count):
        return [(int(n.attrib['sura']), int(n.attrib['aya'])) for n in section(path, count)]
    verses = [(s, a) for s, n in enumerate(section('./suras/sura', 114), 1)
              for a in range(1, int(n.attrib['ayas'])+1)]
    starts = pairs('./pages/page', 604)
    quarters = pairs('./hizbs/quarter', 240)
    if quarters[::8] != pairs('./juzs/juz', 30) or len(verses) != 6236:
        raise ValueError('Inconsistent metadata')
    page = 0
    sequence = []
    for ref in verses:
        if page < len(starts) and ref == starts[page]:
            page += 1
        sequence.append((*ref, page))
    if page != 604 or sequence[0][-1] != 1:
        raise ValueError('Invalid page order')
    lookup = {(s,a):p for s,a,p in sequence}
    return dict(source=expected, verses=digest(sequence),
                divisions=digest([(*ref, lookup[ref]) for ref in quarters]))


def validate(pages, divisions, pins, source):
    if pins['source'] != source or len(pages) != 604:
        raise ValueError('Page reference changed')
    sequence = []
    for number in range(1, 605):
        width, height, _, regions = pages[str(number)]
        if not regions or type(width) is not int or type(height) is not int:
            raise ValueError(f'Invalid page {number}')
        refs = set()
        for row in regions:
            s, a, left, top, right, bottom = row
            if not all(type(v) is int for v in row) or not (
                    0 <= left < right <= width and 0 <= top < bottom <= height):
                raise ValueError(f'Invalid selection bounds on page {number}')
            refs.add((s, a))
        sequence.extend((*ref, number) for ref in sorted(refs))
    if len(sequence) != 6236 or digest(sequence) != pins['verses']:
        raise ValueError('Verse to page mapping changed')
    if len(divisions) != 240 or digest(divisions) != pins['divisions']:
        raise ValueError('Division mapping changed')


if __name__ == '__main__':
    source = json.loads((OUT/'datasets.json').read_bytes())['referenceHash']
    result = reference((ROOT/'build/quran-data.xml').read_bytes(), source)
    validate(json.loads((ROOT/'assets/madani/index.json').read_bytes())['pages'],
             json.loads((ROOT/'assets/madani/divisions.json').read_bytes()), result, source)
    (OUT/'page-reference.json').write_bytes((json.dumps(result, indent=2)+'\n').encode())
    print('Matched all 6236 verse locations and 240 division references')
