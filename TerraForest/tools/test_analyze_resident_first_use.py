# SPDX-License-Identifier: 0BSD
"""Small fault injections for the first-use gates. No engine or local captures."""
import copy
import unittest

import analyze_resident_first_use as reader


def row(frame):
    result = [frame, frame-1]
    result.extend([[10*i+1, 10*i+3, i, 0, i, 0, 0, 0, 0] for i in range(7)])
    return result


def sample():
    x = dict(events=[], instances=1, slides=1, contacts=1, states=[[1,2,3,4]],
             restore=dict(handoff='abc', identity=1, pending=2, published=3, save='saved', states=[[5,6]]))
    f = dict(initial=[1], ordered=[[False,'packet','decision']], restored=[], route=[], events=[], checks=[],
             sample=dict(geometry='cloud'), pressure=[], binding=[1], worlds=[],
             deferred=dict(published=4, writes='store', history=[2], geometry='same'))
    return x,f


def completion():
    return dict(enabled=True, armed=0, missing=0, pending=0, late=0, attached=2, solved=2,
                withdrawn=0, catch_up=0, max_us=3000, max_tail_us=50, max_receive_us=30, misses=0)


class FirstUse(unittest.TestCase):
    def test_exact_wall_and_probe_cost(self):
        r = row(2)
        reader.timeline([r],2,1)
        self.assertEqual(reader.segments(r),[10,10,10,10,10,12])
        self.assertEqual(sum(reader.segments(r)),reader.span(r))
        self.assertFalse(reader.exceeded(30000,10**7))
        self.assertTrue(reader.exceeded(30001,10**7))

    def test_missing_or_unordered_boundary(self):
        for damage in (lambda r: r.pop(4),lambda r: r[6].__setitem__(0,4),
                       lambda r: r[5].__setitem__(2,0),lambda r: r.__setitem__(1,17)):
            r = row(2)
            damage(r)
            with self.assertRaises(ValueError):
                reader.timeline([r],2,1)
        with self.assertRaises(ValueError):
            reader.timeline([row(2), row(3)],2,2)

    def test_deadline_and_catch_up(self):
        good = completion()
        reader.complete({'completion':good},2)
        reader.complete({'completion':dict(good,catch_up=1)},2,True)
        for k in ('armed','pending','missing','late','withdrawn','catch_up','solved','attached'):
            with self.assertRaises(ValueError):
                reader.complete({'completion':dict(good,**{k:1})},2)

    def test_cancel_edit_and_join(self):
        ok = dict(submitted=4,dequeued=4,launches=4,joined=4,queued=0,launch_failures=0,
                  outstanding=0,held=0,discarded=2,invalidations=1,queue_high=2,overlap_dispatches=1)
        reader.queues(ok,4,2,1)
        for k in ok:
            with self.assertRaises(ValueError):
                reader.queues(dict(ok,**{k:ok[k]+1}),4,2,1)

    def test_raw_order_is_separate_from_delivery(self):
        old = sample()
        new = copy.deepcopy(old)
        new[0]['states'][0][3] = 100
        new[0]['restore']['states'][0][1] = 100
        reader.compare(old,new)
        new[1]['ordered'][0][1] = 'other'
        with self.assertRaises(ValueError):
            reader.compare(old,new)

    def test_no_geometry_pose_timing_or_store_relaxation(self):
        paths = [(0,'states',0,2),(0,'restore','states',0,0),(0,'restore','save'),(0,'restore','published'),
                 (1,'binding',0),(1,'initial',0),(1,'sample','geometry'),(1,'ordered',0,2),
                 (1,'deferred','writes'),(1,'deferred','published'),(1,'deferred','history',0)]
        for path in paths:
            new = obj = sample()
            for k in path[:-1]:
                obj = obj[k]
            obj[path[-1]] = 'different'
            with self.assertRaises(ValueError):
                reader.compare(sample(),new)

    def test_both_deaths_need_contacts(self):
        pose = ['pose','raw',[False,'bytes','support']]
        dual = dict(geometry=[], name='both', states=[[],[],[pose,['other']]])
        with self.assertRaises(ValueError):
            reader.pressure_signature(dual)
        dual['states'][2][1] = copy.deepcopy(pose)
        before = reader.pressure_signature(dual)
        dual['states'][2][1][1] = 'reordered'
        self.assertEqual(before,reader.pressure_signature(dual))
        dual['states'][2][1][2][0] = True
        with self.assertRaises(ValueError):
            reader.pressure_signature(dual)

    def test_screen_never_borrows_a_faster_capture(self):
        def work(length):
            tick = row(2)
            tick[-1][1] = length+1
            timing = dict(rest_us=6200,last={'build_us':7400})
            worlds = [dict(timeline=[tick]*116,collision=timing)]*2
            return {'qpc':1000000}, dict(worlds=worlds,extra=[{'delivery':{'build_us':10100}}])
        samples = [None,None,None,work(12000),None,work(13200)]
        text = reader.cost_screen(samples)
        self.assertIn('F1 death | 12.000 | 7.400 | 4.600',text)
        self.assertIn('F2 dual death | 13.200 | 10.100 | 3.100',text)
        samples[-1] = work(10000)
        with self.assertRaises(ValueError):
            reader.cost_screen(samples)

    def test_first_stream_difference_keeps_both_clocks(self):
        actual = bytearray(6*64)
        actual[3*64] = 1
        actual[4*64+32] = 2
        self.assertEqual(reader.divergence(bytes(6*64),actual),[3,1,4,1])
        with self.assertRaises(ValueError):
            reader.divergence(bytes(5*64),actual)
        # A failed reference also prevents a positive decision.
        world = [('D',dict(stream={'matched':False}),None)]
        self.assertEqual(reader.barriers([],[],world),['streamed repeatability'])

    def test_simultaneous_barriers_are_not_net_savings(self):
        tick = row(2)
        tick[-1][1] += 30000
        world = dict(timeline=[tick],first={'supply':{'overruns':1}})
        frames = [({'qpc':10**7},dict(enabled=True,worlds=[world]))]
        report = {'completion':dict(completion(),misses=1)}
        groups = [('F',60,True,dict(cases=[dict(service=[[0,0,1,100],[1,1,1,751]])]),report)]
        report['supply'] = {'overruns':0}
        forest = [('F',{'lease':{'overruns':1},'stream':{'matched':True}},report)]
        self.assertEqual(reader.barriers(frames,groups,forest), ['fixed steps','forest preparation','forest steps',
                                                               'refill','reload steps','saved preparation'])


if __name__ == '__main__':
    unittest.main()
