# SPDX-License-Identifier: 0BSD
"""Bounded temporary storage for publishing the shared survivor hand source."""
from pathlib import Path
import hashlib

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
LAB = HERE.parent/'lab_survivor'
SOURCE = LAB/'survivor.glb'
BEFORE = 'b3006ed3a996f7e9e1a38b34abccda53514496e91e519fe7416644be8ab4939c'
REPORTS = ROOT/'reports/survivor_hand_release'
WORK = ROOT/'.build/survivor_hand_release'
STAGE = WORK/'survivor.glb'
BACKUP = WORK/(BEFORE+'.glb')
REFERENCE = WORK/'hands.res'
LIBRARY = WORK/'hands-4f8097f2.res'
# The existing GLB recovery and its measured extraction remain in place.
# A further 256 MiB is for the single swap, 10 MiB for isolated evidence.
ALLOWANCE = 9_152_709 + 10*1024**2
TEMP = (272+256)*1024**2
# Logical bytes of the earlier development evidence stay in its own budget.
PLANS = dict(contour=1350, proof=920, sealed=940, roundtrip=2150, published=86, cache=136, lighting=1430)
PLANS.update(wristframes=464, wristmovie=3552, hinge=96, form=1190, skin=1090, alternating=96, controls=100, objects=115, identity=940, wrist=1460, recapture=192, replay=192)
RIG = {'replay':'--rig-source-control', 'recapture':'--rig-source-check'}
SCRIPTS = dict(hinge='thumb_articulation', form='form_review', skin='skin_review_pose', alternating='hand_cost', wrist='wrist_review', identity='hand_identity', controls='studio', objects='handling', contour='heel_review', proof='form_review', sealed='hand_identity',
               roundtrip='roundtrip', published='roundtrip', cache='hand_parity', lighting='hand_views')
OUTPUTS = dict(hinge=[], form=['form.jpg','form.bin','support.bin'], skin=['skin.jpg','surface.bin'], alternating=['cost.csv'], wrist=['wrist.jpg','wrist.csv'], identity=['identity.jpg','profiles.csv'], controls=['motion_audit.csv'], objects=['poses.csv','contact.csv'], contour=['heel.jpg','contour.bin'], proof=['form.jpg','support.bin'], sealed=['identity.jpg','profiles.csv'],
               roundtrip=['imported.jpg','body.jpg','first.jpg'], published=[], cache=['surface.csv'],
               lighting=['sheet.jpg','lighting.csv'])
for mode in ('wristframes', 'wristmovie'):
    SCRIPTS[mode] = 'hand_motion'
    OUTPUTS[mode] = ['views.jpg' if mode=='wristframes' else 'hands.mp4']
for name in RIG:
    SCRIPTS[name] = 'humanoid_rig'
    OUTPUTS[name] = []
CANDIDATE = ('proof','sealed','roundtrip','cache','lighting','alternating')
EXTRACT = ('cache','lighting','sealed','alternating')
WEAPONS = ('contour','proof','sealed','identity','wrist','skin','form')


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def reserve(storage, before, expense, planned=0):
    def size(directory):
        if directory.is_symlink() or directory.is_junction():
            raise OSError('Refusing to use a linked hand study directory')
        return storage._subtree(directory, reject_links=True)[0] if directory.exists() else 0
    reports, held = size(REPORTS), size(WORK)
    if expense+reports>ALLOWANCE or held+planned>TEMP:
        raise OSError('Preserve the previous hand evidence. Study allowance exhausted.')
    limits = dict(storage.LIMITS, reports=before['reports']-reports+ALLOWANCE,
                  scratch=before['scratch']-held+TEMP)
    return storage.admit(ROOT, report_bytes=expense, scratch_bytes=planned, world_bytes=0, limits=limits)
