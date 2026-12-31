# SPDX-License-Identifier: 0BSD
"""Read-only checks on the active survivor, including rejection of stale surfaces."""
import math
import struct
import sys
import unittest

from handoff import LAB, SOURCE, STAGE

sys.path.insert(0,str(LAB))
from expand import previous, resolve_hands
from hashlib import sha256
from hand_source import authored_hands, fit, contour, validate_change, block, ROWS, INSIDE
from pack_survivor import fitted


class HandSource(unittest.TestCase):
    path = SOURCE

    @classmethod
    def setUpClass(cls):
        packet = cls.path.read_bytes()
        cls.spec, cls.latest = fitted(packet)
        original, cls.construction = fitted(previous(packet))
        if cls.spec != original:
            raise ValueError("Hand data layout changed")
        cls.hand = cls.spec["hands"]
        cls.base = cls.hand["base"]

    def test_motion_uses_exact_hand_prefix(self):
        _, _, prefix = authored_hands(self.spec, self.latest)
        capture = {k:v for k,v in self.spec.items() if k not in ("palm","hands")}
        signature = sha256(prefix).hexdigest()
        source = (self.spec,self.latest)
        self.assertEqual(self.spec, resolve_hands(dict(capture,hand_source=signature), self.latest,source))
        for blob, keys in [(self.construction,{}), (self.latest,{"palm":self.spec["palm"]}),
                           (self.latest,{"hands":self.hand}), (self.latest,{"hand_source":"0"*64})]:
            with self.assertRaises(ValueError):
                resolve_hands({**capture,"hand_source":signature,**keys},blob,source)

    def test_strip(self):
        self.assertTrue(self.latest != self.construction, "Stale pre-contour surface")
        validate_change(self.spec,self.construction,self.latest)
        # Reopening an approved hand requires no second operation.
        data = contour(self.spec,self.latest)
        self.assertTrue(self.latest==fit(self.spec,self.latest,data))
        self.assertEqual(block(self.latest,self.hand["chart"]), block(self.latest,self.base["uv2"]))

    def test_stable_hands_on_recapture(self):
        same = authored_hands(self.spec, self.latest)
        other = dict(self.spec, clips={})
        moved = bytearray(self.latest)
        moved[-1] ^= 1
        self.assertTrue(same==authored_hands(other, moved))
        for ref in (self.base["uv"], self.hand["closed"]["v"],
                    self.hand["poses"]["Cup"]["v"], self.spec["palm"]):
            changed = bytearray(self.latest)
            changed[ref[0]] ^= 1
            self.assertTrue(same!=authored_hands(self.spec, changed))
        with self.assertRaises(ValueError):
            authored_hands(dict(self.spec, palm=[0, 20]), self.latest)
        self.assertTrue(same!=authored_hands(dict(self.spec, hands=dict(self.hand, inventory={})),self.latest))
        self.assertTrue(same!=authored_hands(self.spec, self.construction))

    def test_reviewed_body_boundary(self):
        # A matching prefix cannot authorise changes to the torso or motion.
        moved = bytearray(self.latest)
        moved[-1] ^= 1
        with self.assertRaises(ValueError):
            validate_change(self.spec,self.construction,moved)
        self.assertEqual(block(self.latest,self.spec["palm"]),block(self.construction,self.spec["palm"]))
        for key in ("base","closed"):
            for channel in ("c","i"):
                self.assertEqual(block(self.latest,self.hand[key][channel]),
                                 block(self.construction,self.hand[key][channel]))

    def test_thumbnail_and_wrist(self):
        # The thumbnail uses eight signed shader samples on both charts.
        thumb = self.hand["original"] - 241
        expected = [155,156,157,171,172,173,188,189]
        for key, start in [("base",thumb-225),("closed",thumb)]:
            surface = self.hand[key]
            def values(source,slot,kind):
                return list(struct.iter_unpack(kind,block(source,surface[slot])))
            flag = values(self.latest, "uv2", "<2f")
            prior = values(self.construction, "uv2", "<2f")
            self.assertEqual([j for j,(_,y) in enumerate(flag[start:start+241]) if y<0],expected)
            v = values(self.latest, "v", "<3f")
            band = [j for j in range(921) if -.013 < v[j][1] < .005]
            self.assertGreater(len(band),20)
            old, new = (sum(math.floor(abs(chart[j][1])) for j in band) for chart in (prior,flag))
            self.assertLess(new,.35*old)
            self.assertGreater(new,0)
            for i in band:
                # The embedded construction predates the heel correction.
                # That strip intentionally moved U but kept the pigment.
                if key=="base" and i in INSIDE:
                    self.assertEqual(math.floor(flag[i][0]),math.floor(prior[i][0]))
                else:
                    self.assertEqual(flag[i][0],prior[i][0])
                self.assertAlmostEqual(abs(flag[i][1])%1,abs(prior[i][1])%1,places=4)

    def test_arm_chart(self):
        # Follow the same circumferential samples on both layouts. The
        # broad side used to stretch a few texels over a wide area.
        for key in ("base","closed"):
            surface = self.hand[key]
            def read(data, slot, kind):
                return list(struct.iter_unpack(kind, block(data,surface[slot])))
            before, after = [read(data,"uv","<2f") for data in (self.construction,self.latest)]
            xyz = read(self.latest,"v","<3f")
            samples = range(40*9,40*9+18)
            spacing = [math.dist(after[i],after[i+1])/math.dist(xyz[i],xyz[i+1]) for i in samples]
            self.assertLess(max(spacing)/min(spacing),1.4)
            count = 0
            for tri in read(self.latest,"i","<3i"):
                if not any(before[i]!=after[i] for i in tri if 160<=i<520):
                    continue
                def area(chart):
                    (x,y),(a,b),(c,d) = (chart[i] for i in tri)
                    return (a-x)*(d-y)-(c-x)*(b-y)
                # The older heel authoring straightened the mirrored UV
                # turn at 536. Its corrected orientation must survive.
                if key=="base" and set(tri)=={497,537,536}:
                    self.assertLess(area(before),0.)
                    self.assertGreater(area(after),0.)
                else:
                    self.assertGreater(area(before)*area(after),0.)
                count+=1
            self.assertGreater(count,500)

    def test_texture_spacing(self):
        u = list(struct.iter_unpack("<2f",block(self.latest,self.base["uv"])))
        inside = list(struct.iter_unpack("<2f",block(self.latest,self.base["uv2"])))
        for row in ROWS:
            samples = [v[0]%1 for v in inside[row-9:row+2]]
            self.assertGreater(min(a-b for a,b in zip(samples,samples[1:])),.001)
        # Exclude the mirrored digit and wrist boundaries. Every triangle
        # on the outer palm must keep the same orientation in the skin map.
        strip = {i+j for i in ROWS for j in range(-2,7)}
        areas = []
        for face in struct.iter_unpack("<3i",block(self.latest,self.base["i"])):
            if not strip.issuperset(face):
                continue
            (x,y),(a,b),(c,d) = (u[i] for i in face)
            areas.append((a-x)*(d-y)-(c-x)*(b-y))
        self.assertEqual(len(areas),144)
        self.assertGreater(min(areas),0)

    def test_reject_stale_shape(self):
        for label in ("Cup","Fist","Pinch","Cradle","LeftPoint"):
            stale = bytearray(self.latest)
            pos,size = self.hand["poses"][label]["v"]
            stale[pos:pos+size]=self.construction[pos:pos+size]
            with self.assertRaises(ValueError,msg=label):
                validate_change(self.spec,self.construction,stale)

    def test_reject_out_of_scope_edits(self):
        for ref,offset in ((self.base["v"],1423*12),(self.base["v"],695*12),
                           (self.hand["feed"]["n"],12),(self.hand["closed"]["v"],12),
                           (self.hand["chart"],0),(self.base["i"],24)):
            other = bytearray(self.latest)
            other[ref[0]+offset] ^= 1
            with self.assertRaises(ValueError):
                validate_change(self.spec,self.construction,other)

    def test_reject_shape_or_pigment_changes(self):
        for slot,where,value in (("v",693,float('nan')),("v",693,1.0),("uv2",695,-255.1)):
            start = {"v":0,"uv2":8*3087}[slot]
            width = 3 if slot=="v" else 2
            data = bytearray(contour(self.spec,self.latest))
            struct.pack_into("<f",data,4*(start+where*width),value)
            with self.assertRaises(ValueError):
                fit(self.spec,self.construction,data)


if __name__=="__main__":
    if "--candidate" in sys.argv:
        HandSource.path=STAGE
        sys.argv.remove("--candidate")
    unittest.main()
