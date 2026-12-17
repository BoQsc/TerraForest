# SPDX-License-Identifier: 0BSD
"""Offline failure injections for the one-world presentation checks."""
import copy
import unittest

import analyze_resident_display as display


def status():
    return dict(actors=0,views=0,pending=0,attached=1,retired=1,sources=40,peak_views=4,
                peak_actors=1,created=1,draws=23,denied=2,published=9,compiled=1,meshes=23,
                bones=59,binds=59,max_error=2.4e-7,compile_us=2000)


def camera_data():
    states = ('hz','zh','mz','oz','hh','ab','cc')
    def key(c):
        return f'{ord(c):064x}'
    frames = [[name,list(map(key,state)),[[[0.1,0.2]]*4]*2]
              for name,state in zip(display.IMAGES,states,strict=True)]
    pairs = [[display.IMAGES[a],i,display.IMAGES[b],j,0 if equal else 2000,equal]
             for a,i,b,j,equal in display.PAIRS]
    return dict(passed=True,frames=frames,comparisons=pairs,status=status())


def control():
    return dict(mode='control',records=display.expected_views('control'),denied=[],
                bindings=[[i,40,0] for i in display.BINDINGS],attacks=copy.deepcopy(display.ATTACK),
                authority=[copy.deepcopy(display.ATTACK),['a'*64]*99],drained=[],
                work=[[1]*8]*8,contact_ticks=[[1]*8]*105)


class PresentationChecks(unittest.TestCase):
    def test_view_timeline(self):
        for case in set(display.CASES):
            rows = display.expected_views(case)
            self.assertEqual(len(rows),26)
            if case=='dual':
                self.assertEqual(rows[4],['28',[0,23],[14,0]])
                self.assertEqual(rows[5],['other28',[14,0],[0,23]])
                self.assertEqual(rows[10],['96',[0,0],[14,0]])
                self.assertEqual(rows[12],['112',[14,0],[0,23]])
                self.assertEqual(rows[-2],['attack96',[14,0],[14,0]])
                self.assertEqual(rows[-1],['attack102',[14,0],[0,23]])
            if case=='absent':
                self.assertTrue(all(a==b==[0,0] for _,a,b in rows))
            if case=='single':
                self.assertTrue(all(a==[14,0] and b==[0,0] for _,a,b in rows))
        with self.assertRaises(ValueError):
            display.expected_views('unknown')

    def test_strike_and_history(self):
        baseline = display.arena(control(),'control')
        for change in ('sequence','state','damage','turn','skin','alias','pending','meter'):
            data = control()
            if change=='sequence':
                data['records'].pop()
            if change=='state':
                data['authority'][1][21] = 'f'*64
            if change in ('damage','turn'):
                for event in (data['attacks'][0],data['authority'][0][0]):
                    event[1 if change=='damage' else 3] += 1
            if change=='skin':
                data['bindings'][3][1] = 63
            if change=='alias':
                data['records'][2][1] = [0,23]
            if change=='pending':
                data['denied'].append(False)
            if change=='meter':
                data['contact_ticks'].pop()
            with self.subTest(change=change), self.assertRaises(ValueError):
                display.arena(data,'control',baseline)

    def test_lifetime_and_skeleton(self):
        display.owner(status(),1,4,1,1,2,9)
        for key in ('actors','views','pending','attached','retired','sources','peak_views',
                    'peak_actors','created','draws','denied','published','compiled','meshes',
                    'bones','binds','max_error'):
            data = status()
            data[key] += 1
            with self.subTest(key=key), self.assertRaises(ValueError):
                display.owner(data,1,4,1,1,2,9)

    def test_camera_isolation(self):
        display.images(camera_data())
        for change in ('empty','swap','alias','moving','cut','threshold','times','missing'):
            data = camera_data()
            frames = data['frames']
            if change=='empty':
                for frame in frames:
                    frame[1] = ['0'*64]*2
            if change=='swap':
                frames[1][1] = frames[0][1]
            if change=='alias':
                frames[4][1][1] = 'e'*64
            if change=='moving':
                frames[2][1][1] = 'e'*64
            if change=='cut':
                frames[-1][1][0] = 'e'*64
            if change=='threshold':
                data['comparisons'][2][4] = 20
            if change=='times':
                frames[0][2][0][1][1] = float('nan')
            if change=='missing':
                data['comparisons'].pop()
            with self.subTest(change=change), self.assertRaises(ValueError):
                display.images(data)

    def test_reject_other_changes(self):
        a = ('engine',dict(save='world',resident={},sources={}))
        b = ('engine',dict(save='world',resident={'probe':'B'},sources={'view':'A'}))
        display.transitions(a,b,{'view'},{'probe'})
        for change in (('engine2',b[1]),('engine',dict(b[1],save='world2')),
                       ('engine',dict(b[1],sources={'view':'A','body':'A'}))):
            with self.assertRaises(ValueError):
                display.transitions(a,change,{'view'},{'probe'})


    def test_batch_is_after_physics_and_bounded(self):
        groups = [[2,1,1,2,1,1,1,1,1],[2,2,1,2,1],[1],[1,1,1,1]]
        rows = [[i,n,False,False,[1,0,0,0,0,0,0,0]] for i,g in enumerate(groups) for n in g]
        rows[0][4][5] = 312
        records = [dict(batches=len(g),peak_pending=max(g),canceled=int(i==3)) for i,g in enumerate(groups)]
        sample = dict(immediate=False,mode='dual',batches=rows,drained=records)
        display.handoff(sample,False)
        for change in ('physics','open','count','duplicate','unbounded','late','missing'):
            d = copy.deepcopy(sample)
            if change=='physics':
                d['batches'][0][2] = True
            if change=='open':
                d['batches'][0][3] = True
            if change=='count':
                d['batches'][0][4][5] -= 1
            if change=='duplicate':
                d['batches'][0][1] += 1
            if change=='unbounded':
                d['drained'][1]['peak_pending'] = 17
            if change=='late':
                d['drained'][3]['canceled'] = 0
            if change=='missing':
                d['batches'].pop()
            with self.subTest(change=change), self.assertRaises(ValueError):
                display.handoff(d,False)


if __name__ == '__main__':
    unittest.main()
