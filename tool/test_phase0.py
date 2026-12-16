import import_dhikr
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from page_integrity import validate
from phase0 import tasbih_items, check_sources, reviewed, OPENSSL, ROLES, inventory, sha, verify
from check_datasets import keys
from check_origins import packages, inspect, quran_fork


class PhaseZero(unittest.TestCase):
    def test_review_identity_and_evidence(self):
        row = dict(reference='test', edition='test', rights='test', reviewer='A B',
                   secondReviewer='C', languageReviewer='D', date='2020-01-01',
                   evidence='test fixture', state='approved', sha256='fixture')
        self.assertTrue(reviewed(row,'fixture'))
        for change in [dict(secondReviewer=' a  B '), dict(languageReviewer='c'),
                       dict(date='2025-02-31'), dict(date='2999-01-01'),
                       dict(evidence=True), dict(sha256='changed')]:
            self.assertFalse(reviewed({**row, **change}, 'fixture'))

    def test_page_corruption(self):
        root = Path(__file__).resolve().parents[1]
        pages = json.loads((root/'assets/madani/index.json').read_bytes())['pages']
        quarters = json.loads((root/'assets/madani/divisions.json').read_bytes())
        pins = json.loads((root/'audit/page-reference.json').read_bytes())
        def check():
            validate(pages, quarters, pins, pins['source'])
        row = pages['1'][3][0]
        for index, value in [(2, -1), (4, 99999), (1, 99)]:
            old = row[index]
            row[index] = value
            with self.assertRaises(ValueError):
                check()
            row[index] = old
        quarters[-1][2] -= 1
        with self.assertRaisesRegex(ValueError, 'Division'):
            check()

    def test_release_source_completeness(self):
        package = dict(version='1',source='hosted')
        probe = dict(**package,registryMatch=True,archiveMatch=True,checkedFiles=1,
                     cacheDifferences=[],cacheExtras=[])
        services = {key:dict(origin='fixture',review='fixture',evidence='fixture',
                             reviewer='fixture',rights='fixture',state='approved')
                    for key in ('QuranEnc','EveryAyah','QuranFlutter','Adhan','Hijri','Native','Device','Future','Tasbih','ArabicDeviceVoice','OpenDua','GeoNames','Compass','ReadingBackup')}
        for key in ('StudyQuranEnc', 'StudyWords', 'StudyTafsir', 'StudyHadith', 'StudyGrammar',
                    'Azan', 'WordTimings', 'JournalDeviceAuth', 'PrayerWidget'):
            services[key] = services['Device'].copy()
        files = {name:dict(rows=6236,unique=6236,sha256='a'*64,sameOrderAndCoverage=True,
                           malformedLines=[],approval='approved',edition='fixture',attribution='fixture',
                           evidence='fixture',rights='fixture')
                 for name in ['quran.txt']+[str(i) for i in range(43)]}
        def run():
            check_sources({'dependencies':{'example':package}},
                          {'packages':{'example':probe}},services,{'files':files})
        run()
        for row, key, value in [(probe,'registryMatch',False),(probe,'archiveMatch','true'),
                                (probe,'checkedFiles',0),(services['Native'],'evidence',' '),
                                (files['quran.txt'],'rows',6235),(files['0'],'rights','')]:
            old=row[key]
            row[key]=value
            with self.assertRaises(ValueError):
                run()
            row[key]=old
        del files['1']
        with self.assertRaisesRegex(ValueError,'coverage'):
            run()

    def test_android_private_data(self):
        from xml.etree import ElementTree as ET
        root=Path(__file__).resolve().parents[1]/'android/app/src/main'
        doc=ET.parse(root/'AndroidManifest.xml')
        prefix='{http://schemas.android.com/apk/res/android}'
        app=doc.find('application')
        self.assertEqual(app.get(prefix+'allowBackup'),'false')
        self.assertEqual(app.get(prefix+'dataExtractionRules'),'@xml/private_data_rules')
        self.assertNotIn('android.permission.RECORD_AUDIO',
                         [e.get(prefix+'name') for e in doc.findall('uses-permission')])
        rules=ET.parse(root/'res/xml/private_data_rules.xml')
        for section in ['cloud-backup','device-transfer']:
            blocked={e.get('domain') for e in rules.findall(section+'/exclude') if e.get('path')=='.'}
            self.assertTrue({'sharedpref','database','file','root','external'}.issubset(blocked))

    def test_tasbih_tampering(self):
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp)/'changed.dart'
            path.write_bytes(import_dhikr.OUT.read_bytes()+b'// new')
            with patch.object(import_dhikr,'OUT',path), self.assertRaisesRegex(ValueError,'locked import'):
                tasbih_items('')
            base=Path(temp)
            (base/'dhikr-after-salah.json').write_bytes(b'[]')
            with patch.object(import_dhikr,'BASE',base), self.assertRaisesRegex(ValueError,'Unexpected Fitrahive'):
                import_dhikr.generate()

    def test_tasbih_dependencies(self):
        data=(Path(__file__).resolve().parents[1]/'lib/data/tasbih.dart').read_text(encoding='utf8')
        original=tasbih_items(data)
        catalog=import_dhikr.generate()
        self.assertEqual(import_dhikr.OUT.read_text(encoding='utf8'),catalog)
        changed=tasbih_items(data,catalog.replace('subhanallah','test',1))
        self.assertNotEqual(original['tasbih.set.after'],changed['tasbih.set.after'])
        self.assertEqual(original['tasbih.set.daily'],changed['tasbih.set.daily'])
        with self.assertRaises(ValueError):
            tasbih_items(data.replace("'glory':33","'glory':0",1))
        with self.assertRaises(ValueError):
            tasbih_items(data.replace("'glory':33","'unknown':33",1))
        self.assertTrue(all(row['state']=='pending' for row in original.values()))

    def test_inventory_coverage(self):
        records = inventory()
        for prefix, size in [('duas.en.',13), ('duas.am.',13), ('hadith.en.',13),
                             ('hadith.am.',13), ('ayat.',4), ('asma.',4), ('dhikr.',import_dhikr.generate().count('  Phrase(')), ('tasbih.set.',8), ('adhkar.',272), ('madani.1405.',604)]:
            self.assertEqual(sum(k.startswith(prefix) for k in records['items']), size, prefix)
        self.assertEqual(len(records['dependencies']), 101)
        self.assertEqual(records['dependencies']['quran_flutter']['source'], 'path')
        self.assertIn('third_party/quran_flutter/assets/quran.txt', records['files'])
        self.assertIn('android/app/proguard-rules.pro', records['files'])

    def test_local_fork_requires_exact_tree(self):
        dep = dict(packages())['quran_flutter']
        _, proof = inspect(('quran_flutter', dep))
        snapshot = {'dependencies': {'quran_flutter': dep}, 'files': quran_fork()}
        def check():
            check_sources(snapshot, {'packages': {'quran_flutter': proof}}, {}, {})
        # Only a matching tree reaches the next independent service review.
        with self.assertRaisesRegex(ValueError, 'Missing service records'):
            check()
        snapshot['files']['third_party/quran_flutter/lib/quran.dart'] = '0' * 64
        with self.assertRaisesRegex(ValueError, 'Local dependency'):
            check()
        with self.assertRaisesRegex(ValueError, 'Unrecognized local'):
            inspect(('other_package', dep))

    def test_android_runtime(self):
        report = json.loads((Path(__file__).resolve().parents[1]/'audit/android-runtime.json').read_bytes())
        self.assertEqual(set(report), {'debug','release'})
        for variant in report.values():
            self.assertEqual(variant['failures'], 0)
            self.assertIn(':app', variant['projects'])
            self.assertTrue(variant['modules'] and variant['artifacts'])
            for item in variant['artifacts']:
                self.assertIn(item['module'], variant['modules'])
                self.assertRegex(item['sha256'], '^[0-9a-f]{64}$')

    def test_reject_broken_rows(self):
        self.assertEqual(keys(b'1|1|x\n1|2|\n1|3|too|many')[1], [2,3])

    def test_signature_boundary(self):
        payload = b'controlled test fixture'
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            private = folder/'temporary.key'
            def openssl(*args):
                subprocess.run([OPENSSL,*args],check=True,input=payload,capture_output=True)
            keys = {}
            for role in ROLES:
                public = folder/f'{role}.pem'
                openssl('genpkey','-algorithm','EC','-pkeyopt','ec_paramgen_curve:P-256','-out',private)
                openssl('pkey','-in',private,'-pubout','-out',public)
                openssl('dgst','-sha256','-sign',private,'-out',folder/f'{role}.sig')
                keys[role] = sha(public.read_bytes())
            verify(payload,folder,keys)
            # Same key, different line endings, valid duplicate signature.
            original = (folder/'scholar.pem').read_bytes()
            alternate = original.replace(b'\r\n', b'\n').replace(b'\n',b'\r\n') + b'\n'
            other = folder/'second_review.pem'
            signature = folder/'second_review.sig'
            saved = other.read_bytes(), signature.read_bytes()
            other.write_bytes(alternate)
            signature.write_bytes((folder/'scholar.sig').read_bytes())
            with self.assertRaisesRegex(ValueError, 'Repeated reviewer'):
                verify(payload,folder,dict(keys,second_review=sha(alternate)))
            other.write_bytes(saved[0])
            signature.write_bytes(saved[1])
            with self.assertRaises(ValueError):
                verify(payload,folder,{})
            with self.assertRaises(subprocess.CalledProcessError):
                verify(payload+b' altered',folder,keys)
            (folder/'publisher.sig').unlink()
            with self.assertRaises(subprocess.CalledProcessError):
                verify(payload,folder,keys)


if __name__ == '__main__':
    unittest.main()
