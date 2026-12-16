# SPDX-License-Identifier: 0BSD
"""Verify the bounded saved-pose shape experiment. Offline only."""
import argparse
from collections import namedtuple
import hashlib
import json
from pathlib import PureWindowsPath
import re
import statistics
import struct
import sys

import analyze_fixed_simulation as fixed
import retained_artifacts as retained

require,table = fixed.require,fixed.table
ROOT = fixed.ROOT
CHECKS = ROOT/'reports/checks'
DOC = ROOT/'docs/RUNTIME_IMPLEMENTATION_PLAN.md'
REFERENCE = ('20261216T150916098952Z','a8d8a70a451aaa14107c07aa7a8a4dd250aae9e19f7859fcbb823d22bef96b87')
PHASES = 'idle admit configure pose prepare fit publish tail'.split()
ORDER = 'AA'+'AB'+'BA'+'AB'+'BA'+'AB'
SLOT,TAIL = 96,32
ROW = namedtuple('Row', 'tick index record phase qpc cycles cpu switches rest rest_cycles rest_cpu '
                 'static_net objects nodes private rss peak_rss static bones awake active pairs moving '
                 'pool_cycles pool_cpu pool_start pool_end')
PACK = struct.Struct('<'+str(len(ROW._fields))+'q')
TRANSFER = ('tests/pose_shape_transfer.gd','tests/prepared_pose_shapes.gd','tools/run_pose_shape_transfer.py',
            'tools/maintain_homestead_captures.py','tools/analyze_fixed_simulation.py')


EVIDENCE = (
    ('20261216T160521348788Z', '4eeb883817f825f492b3d542d4d70ddbdbfa7aee2d98d204e2e4a43dbffb3878',
     'e71b707ac48124f6a81d15be59fbf6160d879f2818243e74901c6c5d5b0f57b4'),
    ('20261216T160543757748Z', '69f49b01175ce879a7a947d07915d48b939f619987051f4518dc5a40f9f263f1',
     '97bc8a17d9235a5365614aaa61e1b2752ce69da8d4ee31e05db6ff20f2614857'),
    ('20261216T160633667072Z', '0b4534092bdebe3361e009374130397ff453cdbf906c0d3043d80c74d6f31a4e',
     '3b5e7abbf6e6f854d03cbe38f494f27e78f5d66a2dd5302ff2112cad53de1f1c'),
    ('20261216T160656731141Z', 'ca14b81962711254efadcdbfb5d0606782bd703064c6659e3263746526243bd3',
     '055ccfcd7aa9d7638d9e5bdafdc683ccdd01b41ad5f5c8327db80a342486c9bc'),
    ('20261216T160724058168Z', '88a1032157dad65ead7b62b76c94fd78bc9d91e411a98a21743e8473f75de5dc',
     '3ef825dc91b72940cb68e7052f3790c969423f0b0808a570a262d0ffe179b44b'),
    ('20261216T160751865094Z', '603bf75c3a35e8faf31a94de23ebd1311f8b2a71ac4423d4aa07a0a0d40a5686',
     '7879ca05f26b4447a397a2db3cd05ec7b4c9b3f287a4f8ccfb91ab3dc7a1ff66'),
    ('20261216T160810284991Z', '82ce59d423c81d66f56664d9cbdc912dce67223fc22f4baa6b20aef93d187625',
     'cac38ac8e23ea8618e7f43d25772257c0c362eb73fba69cbad59eeaa5e1d07c3'),
    ('20261216T160828180510Z', '489be601bc88e196b58f944ffbcbb2f5c0251dda42d9512eccf8860c36062b5b',
     '649ac50a2f945c3c710aefa92f98019ada739d66f89f8edb46a3f2e60e618b36'),
    ('20261216T160845470724Z', '91dbb6b48784ed324484cca58a72c0f54aebccb9207880144fafd9e1f2507cf5',
     '88d84235bd82c579aa2dbcc3835045196ed7611add30e48dbb86c557f2efa055'),
    ('20261216T160908884583Z', 'df0ae1059cd78e3f4cfeb02b311c1066837cf5ed4cca5b975c7ba325dc0ea9d8',
     'a95e87198714cedd5f4eb11fdd1fb1a5b529ec54678ea77c0de811b4f58c16a7'),
    ('20261216T160936495177Z', '939148d8308113dc61c1c3457e309edc2d6ba6d5e48023408c3bce75dcc7e0f3',
     '08c3651835ca00c53c2f0a7d3fc4531dae6faf0d9028d2305be396833d26ec86'),
    ('20261216T161004557484Z', 'a91c6b570ee531b049d998b5298261bd100a66df314ac023b06e31026e900cf6',
     '2e9b98a160fbd83bf002d8ec8e5eb0ded47c93e2dce803265a3b9090ab5a36f8'),
)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def read_receipt(stamp, mode):
    require(re.fullmatch(r'\d{8}T\d{12}Z',stamp) and mode in ('A','B'), 'Unexpected capture')
    folder = CHECKS/stamp
    raw = (folder/'run.json').read_bytes()
    m = json.loads(raw)
    log = fixed.read_check_console(folder)
    fixed.validate_process(m)
    pin = dict(m['fixed_inputs'])
    fresh = pin.pop('transfer')
    reference = (CHECKS/REFERENCE[0]/'run.json').read_bytes()
    require(sha(reference)==REFERENCE[1],'Unverified Steam reference')
    old = json.loads(reference)['fixed_inputs']
    old.pop('witness')
    require(pin==old and len(pin['sources'])==384 and pin['save']==fixed.SAVE and
            m['engine_sha256']==pin['engine']==fixed.ENGINE and m['mode']==mode and m['utc']==stamp and
            set(fresh)==set(TRANSFER) and all(fixed.sha(key) for key in fresh.values()) and
            fresh[TRANSFER[0]]==m['test_sha256'] and
            m['native_sha256']=={k:v for k,v in pin['sources'].items() if k.endswith('.dll')} and
            m['admission']['planned_report_bytes']==16*2**20, 'Changed transfer controls')
    cmd = m['command']
    require(cmd[1]=='--path' and cmd[3]=='--log-file' and PureWindowsPath(cmd[4]).parent.name==stamp
            and cmd[5:12]==['--headless','--fixed-fps','60','--script','res://'+TRANSFER[0],'--','--temporary']
            and re.fullmatch('--world-slot=check_[0-9a-f]{32}',cmd[12])
            and cmd[13]=='--derived-cache=user://pose_shape_transfer_'+cmd[12].split('_')[-1]
            and cmd[14]=='--check-evidence-dir='+str(PureWindowsPath(cmd[4]).parent)
            and cmd[15:]==['--lab-exclusive-runtime','--lab-runtime-watch','--crowd-steps',
                           '--spacing-lab','--spacing-clock-replay','--fixed-simulation','--shape-transfer-'+mode],
            'Wrong component schedule or launch mode')
    return m, log, (stamp,sha(raw),sha(log))


def decode(log, mode):
    lines = log.decode('utf-8-sig').splitlines()
    require(fixed.one(lines,'POSE_TRANSFER_COMPLETE')=='true','Incomplete transfer')
    meta = json.loads(fixed.one(lines,'POSE_TRANSFER'))
    n = len(fixed.IDS)
    ticks = SLOT*n+TAIL
    require(meta['version']==2 and meta['section']==fixed.SECTION
            and meta['width']==len(ROW._fields) and meta['phases']==PHASES and meta['hz']==10000000
            and 0<meta['workers']<=64 and meta['length']==ticks*(PACK.size+32)
            and [m['mode'] for m in meta['packages']]==[mode], 'Different transfer schema or order')
    parts,total = [],0
    for line in lines:
        if line.startswith('POSE_CHUNK '):
            _,offset,chunk = line.split(' ')
            require(int(offset)==total and 0<len(chunk)<=8192 and total<2**21,'Missing transfer packet')
            total+=len(chunk)
            parts.append(chunk)
    data = fixed.unpack(dict(rows=''.join(parts),sha256=meta['sha256']),'rows',1280*1024,meta['length'])
    require(len(data)==meta['length'],'Wrong transfer size')
    raw,h = data[:ticks*PACK.size],data[ticks*PACK.size:]
    require(sha(h)==meta['motion'],'Changed motion digest')
    batch, = meta['packages']
    rows = [ROW(*values) for values in PACK.iter_unpack(raw)]
    require(rows[0].tick==batch['first']>0 and batch['private_after']>0 and batch['free_cycles']>0
            and batch['free_cpu']>=0 and batch['free_qpc']>0 and batch['private_before']>0
            and meta['peak']>=max(r.static for r in rows), 'Invalid memory, timing or release accounting')
    batch.update(steps=rows, motion=h, workers=meta['workers'], peak=meta['peak'])
    validate_batch(batch, n)
    return batch



GEOMETRY = {
    40: '1242972ce4e9c93ff40337898f59728dbc3ef7a3a1ee93a5d7aa6495f1f95747',
    41: 'abee3b2b50a7a9daf590b7b502dc8bc893f44c10267e2c05918b469d604e1588',
    42: '67db32b3afecb8f88b7dd4848de2ef47b910f3752e52405f25c4198ee4bd3c0e',
    43: '1e101123d80b55f5e04e51548cc692845f40a2929f60fc5a000c133fda9e57f6',
    44: 'e629d6cd2b01faaf32beaa16b37a0227734cd6b6f59e2e3307a57723a4fc8a67',
    45: '19e4c7148f315370672d9a900fa88e8a5929f3a61b5921733997e38741894303'}
POINTS = dict(zip(fixed.IDS,(4079,5712,5783,5769,5672,5773),strict=True))


def validate_batch(batch,n):
    require(len(batch['steps'])==n*SLOT+TAIL, 'Truncated schedule')
    tags = batch['records']
    require([e['id'] for e in tags]==fixed.IDS[:n], 'Saved record order changed')
    for index,e in enumerate(tags):
        ident = e['id']
        count = 26 if ident==44 else 44
        require(e['index']==(index+1)*SLOT-1 and e['bones']==(11 if ident==44 else 14)
                and e['segments']==(16 if ident==44 else 32) and e['points']==POINTS[ident]
                and e['rig']==dict(count=count,sha256=GEOMETRY[ident]) and fixed.sha(e['all'])
                and 0<=e['hand_install_us']<=e['install_us'] and 0<=e['joints_us']<=e['activation_us']
                and ('packet' in e)==(batch['mode']=='B'), 'Geometry, installation, or service mismatch')
        if batch['mode']=='B':
            require(len(e['packet'])==5 and e['packet'][:3]==[count,count,e['points']] and min(e['packet'][3:])>=0,
                    'Lost or reused shape packet')
    active = bones = 0
    for i,r in enumerate(batch['steps']):
        j,offset = divmod(i,SLOT)
        require(0<=r.phase<len(PHASES) and r.tick==batch['first']+i and i==r.index
                and min(r.cycles,r.cpu,r.switches,r.qpc,r.rest,r.rest_cycles,r.rest_cpu,
                        r.pool_cycles,r.pool_cpu,r.pool_start,r.pool_end)>=0
                and r.peak_rss>=r.rss>0 and min(r.private,r.static)>0, 'Invalid step counters')
        if j==n:
            require(r.phase==7 and r.record==0,'Missing follow-through')
        else:
            require(r.record==fixed.IDS[j], 'Unexpected restore ID')
            if offset==0:
                require(r.phase==1,'Missed admission')
            elif offset<30:
                require(r.phase in (0,2),'Wrong configuration')
            elif offset==30:
                require(r.phase==3,'Missed pose')
            elif offset==31:
                require(r.phase==4,'Missing preparation boundary')
            elif offset<95:
                require(r.phase in (0,5),'Unexpected fitting action')
            else:
                require(r.phase==6,'Changed activation tick')
                active+=1
                bones+=tags[j]['bones']
        require((r.active,r.bones)==(active,bones) and 0<=r.awake<=bones,'Changed service coverage')
    for j,e in enumerate(tags):
        portion = batch['steps'][j*SLOT:(j+1)*SLOT]
        count = e['rig']['count']
        require(portion[1].phase==2 and e['slices']==count+1 and
                all((r.phase==5)==(32<=r.index%SLOT<32+count) for r in portion),
                'Changed fit slice accounting')


def physical_counts(r):
    return r.bones,r.awake,r.active,r.pairs,r.moving


def validate_equal(batches):
    require(''.join(b['mode'] for b in batches)==ORDER,'Missing paired measurement or changed order')
    baseline = batches[0]
    for b in batches:
        require(b['first']==baseline['first'] and b['workers']==baseline['workers'],
                'Clock start or observed pool changed')
        require(b['motion']==baseline['motion'], 'Physical state changed')
        for ref,e in zip(baseline['records'],b['records'],strict=True):
            require(all(ref[k]==e[k] for k in ('id','index','bones','segments','points','rig','all','slices')),
                    'Changed service or detailed shape identity')
        for ref,r in zip(baseline['steps'],b['steps'],strict=True):
            # Configuration can need a different count of 750 us calls.
            require((ref.phase==r.phase or 0<r.index%SLOT<30 and ref.phase in (0,2) and r.phase in (0,2))
                    and physical_counts(ref)==physical_counts(r), 'Changed physical work or fit schedule')


def totals(batch):
    steps,records = batch['steps'],batch['records']
    after = {e['index']+offset for e in records for offset in range(3)}
    prep = [r for r in steps if r.phase==4]
    fit = [r for r in steps if r.phase==5]
    pub = [r for r in steps if r.phase==6]
    active = fit+pub
    paid = prep+active
    tail = [r for r in steps if r.index in after]
    result = dict(mode=batch['mode'], workers=batch['workers'], motion=sha(batch['motion']),
                  configurations=sum(r.phase==2 for r in steps),
                  fits=len(fit), peak_static=batch['peak'], static_after=batch['static_after'],
                  private_before=batch['private_before'], private_after=batch['private_after'],
                  free_qpc=batch['free_qpc'], free_cycles=batch['free_cycles'], free_cpu=batch['free_cpu'],
                  peak_rss=max(r.peak_rss for r in steps), sampled_private=max(r.private for r in steps),
                  prep_max=max(r.qpc for r in prep), fit_max=max(r.qpc for r in fit),
                  prep_over=sum(r.qpc>7500 for r in prep), fit_over=sum(r.qpc>7500 for r in fit),
                  activation_max=max(r.qpc for r in pub), following_qpc=sum(r.rest for r in tail),
                  following_max=max(r.rest for r in tail), following_cycles=sum(r.rest_cycles for r in tail),
                  following_pool=sum(r.pool_cycles for r in tail), observed_steps=len(steps),
                  probe_max=max(max(r.pool_start,r.pool_end) for r in steps),
                  space_us=sum(e['packet'][4] for e in records if 'packet' in e),
                  max_query_us=max((e['packet'][3] for e in records if 'packet' in e),default=0))
    for k in ('install_us','hand_install_us','activation_us','joints_us'):
        result[k] = sum(e[k] for e in records)
    for name,group in [('prep',prep),('fit',fit),('pub',pub),('active',active),('paid',paid),('all',steps)]:
        for field in ('qpc','cycles','cpu','switches','rest','rest_cycles','rest_cpu','static_net',
                      'objects','nodes','pool_cycles','pool_cpu'):
            result[name+'_'+field] = sum(getattr(r,field) for r in group)
    return result


def compare(rows):
    require(''.join(r['mode'] for r in rows)==ORDER,'Missing cost pair')
    limits = {k:max(1,abs(rows[0][k]-rows[1][k])) for k in ('fit_qpc','fit_cycles')}
    pairs = []
    for i in range(2,len(rows),2):
        a,b = sorted(rows[i:i+2],key=lambda r:r['mode'])
        delta = {k:a[k]-b[k] for k in ('fit_cycles','fit_qpc','paid_qpc','active_qpc','paid_cycles')}
        pairs.append(dict(pair=i//2,order=ORDER[i:i+2],a=a,b=b,saving=delta,
                          clears=all(delta[k]>threshold for k,threshold in limits.items())))
    return limits,pairs


def load_series():
    batches = []
    previous = []
    pin = None
    for expected,mode in zip(EVIDENCE,ORDER,strict=True):
        m,log,actual = read_receipt(expected[0],mode)
        require(actual==expected and m['previous']==previous and expected[0] not in previous,
                'Replaced evidence or changed order')
        if pin is None:
            pin = m['fixed_inputs']
        require(m['fixed_inputs']==pin, 'Changed input set')
        b = decode(log,mode)
        b['receipt'] = expected[0]
        batches.append(b)
        previous.append(expected[0])
    validate_equal(batches)
    return batches


def verify_sources():
    folder = ROOT/'reports/retained_artifacts'
    manifest = folder/'m2-pose-transfer-20261216.archive.json'
    require(retained.digest(manifest)=='567f5003a040e8e60b6749ef6adf7e2213736594e75708135d2fd49ec3303364',
            'Changed local component manifest')
    record = retained.load_manifest(manifest)
    store = retained.Store(folder/'chunks')
    retained.verify(record,store)
    info = record['provenance']
    versions = {e['path']:e['sha256'] for e in record['files']}
    require(versions==info['inputs'] and set(versions)==set(TRANSFER)|
            {'tools/run_fixed_simulation.py','tests/fixed_simulation_cost.gd'},'Changed local prototype')
    require([tuple(entry) for entry in info['captures'][4:]]==list(EVIDENCE)
            and info['excluded']==[r[0] for r in info['captures'][:4]], 'Preflight mixed into timing')
    sources = {e['path']:b''.join(store.get(chunk) for chunk in e['chunks']) for e in record['files']}
    for expected,delta in info['reverse_line_edits'].items():
        lines = sources[delta['path']].decode('utf-8').splitlines(keepends=True)
        for start,stop,content in reversed(delta['edits']):
            lines[start:stop] = [content]
        require(sha(''.join(lines).encode('utf-8'))==expected,'Excluded fixture version changed')
    for stamp,metadata,console in info['captures'][:4]:
        path = CHECKS/stamp
        require(retained.digest(path/'run.json')==metadata and sha(fixed.read_check_console(path))==console,
                'Lost preflight evidence')


def ms(qpc):
    return f'{qpc/10000:.3f}'


def mc(cycles):
    return f'{cycles/1e6:.3f}'


def tables(rows):
    _,pairs = compare(rows)

    def both(p,k,formatter=ms):
        return ' / '.join(formatter(p[side][k]) for side in ('a','b'))

    comparison = table('Pair|Fit ms A / B|Fit Mcycles A / B|Prepare ms A / B|Publish ms A / B|Total ms A / B|Fit clears both',
        [[str(p['pair'])+' '+p['order'],both(p,'fit_qpc'),both(p,'fit_cycles',mc),both(p,'prep_qpc'),
          both(p,'pub_qpc'),both(p,'paid_qpc'),'Yes' if p['clears'] else 'No'] for p in pairs])
    controls = table('Unchanged|Fit ms|Fit Mcycles|Prepare ms|Publish ms|Total ms',
        [['A'+str(i+1),ms(r['fit_qpc']),mc(r['fit_cycles']),ms(r['prep_qpc']),
          ms(r['pub_qpc']),ms(r['paid_qpc'])] for i,r in enumerate(rows[:2])])
    groups = [[p[side] for p in pairs] for side in ('a','b')]

    def by_side(key,scale):
        decimals = 0 if scale==1 else 3
        return [f'{statistics.median(r[key] for r in group)/scale:,.{decimals}f}' for group in groups]

    fields = [('Shape installation inside fit, ms','install_us',1000),
              ('Hand attachment inside installation, ms','hand_install_us',1000),
              ('Live fit, ms','fit_qpc',10000),('Live fit, million caller cycles','fit_cycles',1e6),
              ('Prepare, fit and publish, ms','paid_qpc',10000),
              ('Prepare, fit and publish, million caller cycles','paid_cycles',1e6),
              ('Slowest preparation slot per run, ms','prep_max',10000),
              ('Preparation over 0.750 ms, slots','prep_over',1),
              ('Remainder on activation and next two ticks, ms','following_qpc',10000),
              ('Worker pool across the 608 sampled windows, million cycles','all_pool_cycles',1e6),
              ('Scene release call, ms','free_qpc',10000),
              ('Net objects across the three stages','paid_objects',1),
              ('Net nodes across the three stages','paid_nodes',1),
              ('Net engine memory across the three stages, KiB','paid_static_net',1024),
              ('Engine high water, MiB','peak_static',2**20),
              ('Process peak working set sampled, MiB','peak_rss',2**20),
              ('Private bytes after two settling ticks, MiB','private_after',2**20)]
    summary = table('Median of five measurements per side|A|B',
                    [[label,*by_side(key,scale)] for label,key,scale in fields])
    return dict(controls=controls,comparison=comparison,summary=summary)


def check_document(content, sections):
    for name,value in sections.items():
        start,end = '<!-- shapes:'+name+' -->','<!-- /shapes:'+name+' -->'
        require(content.count(start)==content.count(end)==1 and
                content.split(start)[1].split(end)[0]=='\n'+value+'\n', 'Stale '+name+' table')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check',action='store_true',help='verify the plan against preserved measurements')
    parser.add_argument('--json',action='store_true',help='include per-process counters and thresholds')
    args = parser.parse_args()
    batches = load_series()
    rows = [dict(receipt=b['receipt'],**totals(b)) for b in batches]
    sections = tables(rows)
    limits,pairs = compare(rows)
    if args.check:
        verify_sources()
        check_document(DOC.read_text(encoding='utf-8'),sections)
    if args.json:
        print(json.dumps(dict(rows=rows,limits=limits,savings=[p['saving'] for p in pairs]),indent=2))
    elif not args.check:
        print('\n\n'.join(sections.values()))
    else:
        print('Verified',len(rows),'processes and',sum(r['observed_steps'] for r in rows),
              'ticks.',sum(p['clears'] for p in pairs),'of',len(pairs),'pairs clear both fit thresholds.')
    return 0


if __name__=='__main__':
    sys.exit(main())
