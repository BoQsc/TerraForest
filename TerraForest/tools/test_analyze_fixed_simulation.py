# SPDX-License-Identifier: 0BSD
"""Adversarial checks for the fixed M2 evidence reader. No engine needed."""
import base64
import hashlib
import json
import unittest
import zlib

import analyze_fixed_simulation as report


def schema():
    return dict(control=False,version=1,physics_hz=60,save=report.SAVE,section=report.SECTION,
                ids=report.IDS,counts=report.COUNTS,phases=report.PHASES,actions=report.ACTIONS,
                workers=12,hz=10_000_000,start=7,end=2036,
                probe=dict(busy_cycles=7_000_000,wait_cycles=55_000,worker_cycles=50_000_000,
                           busy_qpc=30_000,wait_qpc=43_000,wait_switches=1,main_qpc=[6,7,9],pool_qpc=[37,41,98]))


def raw_row():
    values=dict.fromkeys(report.COUNTS,0)
    values.update(rss=2,peak_rss=3,private=4,static_before=4,static_after=6,
                  pool_window_qpc=140,pool_open_qpc=12,pool_close_qpc=12,pool_cycles=400)
    row=list(values.values())
    for i in range(len(report.PHASES)+1):
        row+=[100*i+1,100*i+6,200*i+10,156250*int(i>=9),int(i==11),0,int(i==11)]
    return row


def block_row(i):
    return dict(tick=i+100,frame=i+50,index=i,residents=12,contacts=24,routes=0,scans=7,rays=14,
                sweeps=7,damage_milli=0,body_us=1500,remaining=0,active=0,bones=0,awake=0,corpse=0,
                action='tick',restore_us=0,corpse_us=0,worker_wait_us=0)


def fixed_rows():
    rows=[]
    for i in range(576):
        j=i%96
        k=i//96
        row=block_row(i)
        row['action']={0:'admit',1:'configure',30:'pose',31:'fit',95:'publish'}.get(j,'gap')
        row['active']=k+int(j==95)
        row['corpse']=report.IDS[k]
        row['remaining']=(11 if k==0 else 14) if j==30 else 0
        row['bones']=max(14*row['active']-3,0)
        rows.append(row)
    return rows


def fake_receipt():
    items=['tools/run_godot_check.py','tools/run_fixed_simulation.py','tools/simulation_job_frames.py',
           'addons/characters/runtime/zombie.gd','addons/characters/runtime/zombie_world.gd',
           'addons/characters/runtime/assets/Zombie.r4.glb','addons/player_runtime/corpse_loot.gd',
           'project.godot','tests/fixed_simulation_cost.gd']
    native={'bin/'+k+'.windows.template_debug.x86_64.dll':'f'*64 for k in ('tf_runtime','player_runtime','world_runtime')}
    pin=dict(engine=report.ENGINE,save=report.SAVE,sources={**native,**dict.fromkeys(items,'1'*64)},
             meter=dict(files={'meter.dll':'a'*64},key='2'*64),logical=12)
    slot=dict(exclusive=True,borrowed_reservation=True,qualified=True,periodic_sampling=True,
              samples=4,other_jobs=[],errors=[])
    profile=dict(passed=True,error=None,rows=[[1,1,report.QUIET,10,20,5],[2,1,report.QUIET,12,24,7]])
    launch=dict(sha256=hashlib.sha256(json.dumps(pin,sort_keys=True).encode()).hexdigest(),scheme=report.QUIET)
    result={'passed':True,'private_desktop':True,'isolated_render':False,'diagnostics':[],
            'timed_out':False,'cancelled':False,'exit_code':0,'required_text_found':True,
            'launch_error':None,'launch_inputs':launch,'runtime_slot':slot,
            'resources':{'exceeded':False},'process_observer':profile}
    command=['godot','--path','root','--log-file','engine.log','--headless','--fixed-fps','60',
             '--script',report.SCRIPT,'--','--temporary','--world-slot=check_'+'a'*32,
             '--derived-cache=user://fixed_simulation_cost_'+'a'*32,'--check-evidence-dir=folder',
             '--lab-exclusive-runtime','--lab-runtime-watch','--crowd-steps',
             '--spacing-lab','--spacing-clock-replay','--fixed-simulation']
    return dict(result=result,command=command,fixed_inputs=pin,verified_after=True,headless=True,
                persistent=False,packaged=False,engine_sha256=report.ENGINE,native_sha256=native,
                test_sha256='1'*64)


class FixedCosts(unittest.TestCase):
    def test_isolation_and_power(self):
        self.assertFalse(report.validate_receipt(fake_receipt())[1])
        for section,key,value in [('result','private_desktop',False),('runtime_slot','other_jobs',['external']),
                                  ('runtime_slot','periodic_sampling',False),('result','diagnostics',['error']),
                                  ('result','timed_out',True),('result','exit_code',1),('resources','exceeded',True)]:
            m=fake_receipt()
            (m['result'] if section=='result' else m['result'][section])[key]=value
            with self.subTest(key=key),self.assertRaises(ValueError):
                report.validate_receipt(m)
        for index,value in ((1,0),(2,'different scheme'),(0,0)):
            m=fake_receipt()
            m['result']['process_observer']['rows'][1][index]=value
            with self.subTest(index=index),self.assertRaises(ValueError):
                report.validate_receipt(m)

    def test_identity_change_and_forbidden_arguments(self):
        for key in ('engine','save','logical'):
            m=fake_receipt()
            m['fixed_inputs'][key]=None
            with self.subTest(key=key),self.assertRaises(ValueError):
                report.validate_receipt(m)
        for flag in ('--headless','--fixed-fps','60','--temporary','--fixed-simulation','--lab-runtime-watch'):
            m=fake_receipt()
            m['command'][m['command'].index(flag)]='ignored'
            with self.subTest(flag=flag),self.assertRaises(ValueError):
                report.validate_receipt(m)

    def test_separate_profiling_context(self):
        m=fake_receipt()
        m['result']['simulation_jobs']={}
        with self.assertRaises(ValueError):
            report.validate_receipt(m)
        m['command'][1:1]=['--ignore-error-breaks','--remote-debug','tcp://127.0.0.1:5533']
        m['command'].append('--fixed-jobs')
        self.assertTrue(report.validate_receipt(m)[1])
        m['command'][3]='tcp://192.0.2.1:5533'
        with self.assertRaises(ValueError):
            report.validate_receipt(m)

    def test_integrity_and_exact_length(self):
        data=bytes(report.ROW.size*sum(report.LENGTHS.values()))
        payload=base64.b64encode(zlib.compress(data)).decode()
        meta=dict(schema(),length=len(data),sha256=hashlib.sha256(data).hexdigest())
        def lines(info,offset=0):
            return ['FIXED_SIMULATION passed=true','FIXED_DATA '+json.dumps(info),
                    'FIXED_ROWS '+str(offset)+' '+payload]
        self.assertEqual(len(report.decode(lines(meta))[1]),len(data))
        for key,value in [('length',len(data)-1),('control',True),('version',0),('ids',report.IDS[::-1]),
                          ('workers',0),('sha256','0'*64),('phases',report.PHASES[:-1]),
                          ('probe',dict(meta['probe'],wait_switches=0))]:
            with self.subTest(key=key),self.assertRaises(ValueError):
                report.decode(lines(dict(meta,**{key:value})))
        for broken in (lines(meta,1),lines(meta)[:-1],lines(meta)+lines(meta)[-1:]):
            with self.assertRaises(ValueError):
                report.decode(broken)

    def test_disjoint_intervals_keep_coarse_cpu_separate(self):
        row=report.decode_row(raw_row(),10_000_000)
        self.assertEqual(row['step'],110)
        self.assertEqual(sum(row[k] for k in report.PHASES),row['step'])
        self.assertEqual(row['scene'],40)
        self.assertEqual(row['server'],10)
        self.assertEqual(row['delete_cpu'],15625)
        self.assertEqual(row['main_cpu'],15625)
        self.assertEqual(row['main_cycles'],2200)
        self.assertEqual(row['server_cycles'],200)
        self.assertEqual(row['pool_overhang'],4)
        self.assertEqual((row['server_moved'],row['server_switches']),(1,1))

    def test_bad_stamp_or_workers_outside_boundary(self):
        pos=len(report.COUNTS)
        for index,value in ((pos+7,2),(pos+8,78),(pos+9,0),(pos+10,-1),(pos+11,-1),
                            (report.COUNTS.index('pool_window_qpc'),122),
                            (report.COUNTS.index('action'),len(report.ACTIONS))):
            a=raw_row()
            a[index]=value
            with self.subTest(index=index),self.assertRaises(ValueError):
                report.decode_row(a,10_000_000)

    def test_exact_slot_order_and_coverage(self):
        report.verify_block('fixed',fixed_rows())
        for i,k,v in [(0,'corpse',45),(30,'remaining',14),(31,'action','pose'),
                      (94,'remaining',1),(95,'active',0),(191,'action','fit'),
                      (201,'residents',13),(404,'tick',200),(545,'routes',7),(575,'bones',80)]:
            rows=fixed_rows()
            rows[i][k]=v
            with self.subTest(offset=i,key=k),self.assertRaises(ValueError):
                report.verify_block('fixed',rows)
        with self.assertRaises(ValueError):
            report.verify_block('fixed',fixed_rows()[:-1])

    def test_ordinary_queue_must_drain_without_forced_joins(self):
        subset=[r for r in fixed_rows() if r['action']!='gap']
        for i,r in enumerate(subset):
            r.update(index=i,tick=i+100,frame=i+50)
        report.verify_block('ordinary',subset)
        for key,value in [('worker_wait_us',20),('action','gap'),('action','admit')]:
            rows=[dict(r) for r in subset]
            rows[-1][key]=value
            with self.subTest(key=key),self.assertRaises(ValueError):
                report.verify_block('ordinary',rows)

    def test_hidden_and_published_disposal_require_matching_victims(self):
        rows=[dict(block_row(i),victim_nodes=0,victim_shapes=0,victim_bones=0,nodes_net=-2) for i in range(16)]
        for idx,action in ((1,'hold'),(2,'discard'),(5,'discard'),(9,'retire')):
            rows[idx].update(action=action,victim_nodes=78,victim_shapes=16,victim_bones=15,
                             nodes_net=-2 if idx==1 else -81)
        rows[13].update(action='reject_early',victim_nodes=1,nodes_net=-3)
        report.verify_block('cleanup',rows)
        for i,k,v in [(1,'nodes_net',-81),(5,'nodes_net',-2),(9,'victim_shapes',1),
                      (9,'action','discard'),(13,'victim_nodes',78)]:
            changed=[dict(r) for r in rows]
            changed[i][k]=v
            with self.subTest(i=i,k=k),self.assertRaises(ValueError):
                report.verify_block('cleanup',changed)

    def test_partial_match_stops_at_first_divergent_block(self):
        a=[[31,'a','left'],[63,'b','left'],[95,'c','left']]
        b=[[31,'a','right'],[63,'d','right'],[95,'c','right']]
        self.assertEqual(report.matched_prefix({'hashes':{'bare':a,'loaded':b}}),32)
        self.assertEqual(report.matched_prefix({'hashes':{'bare':a,'loaded':a}}),96)
        self.assertEqual(report.work_mismatch([block_row(1)],[dict(block_row(1),contacts=22)]),1)

    def test_unique_paired_receipts_and_unmodified_geometry(self):
        def sample(i):
            return dict(id=str(i),inputs='same',jobs=i>=2,meta=dict(workers=12,
                        events=[dict(id=44,kind=k,rig={'sha256':'a'*64}) for k in ('fixed','ordinary')]))
        runs=[sample(i) for i in range(4)]
        self.assertEqual(report.audit_set(runs),runs)
        for k,v in [('jobs',False),('id','1'),('inputs','changed')]:
            with self.subTest(k=k),self.assertRaises(ValueError):
                report.audit_set(runs[:3]+[dict(runs[3],**{k:v})])
        runs[-1]['meta']['events'][1]['rig']['sha256']='b'*64
        with self.assertRaises(ValueError):
            report.audit_set(runs)

    def test_tables_are_complete_and_exact(self):
        text='<!-- fixed:cost -->\nhello\n<!-- /fixed -->'
        self.assertEqual(report.check_doc({'cost':'hello'},text),1)
        for wrong in ('',text+text,text.replace('hello','other'),text.replace('cost','another')):
            with self.assertRaises(ValueError):
                report.check_doc({'cost':'hello'},wrong)


if __name__=='__main__':
    unittest.main()
